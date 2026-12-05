import 'dart:async';
import 'dart:io' show SocketException;

import 'package:amazon_cognito_identity_dart_2/cognito.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../config/env.dart';
import 'auth_repository.dart';

export 'package:amazon_cognito_identity_dart_2/cognito.dart'
    show CognitoClientException;

/// Segundos mínimos de vida restante del access token antes de refrescar.
const int accessTokenRefreshMarginSeconds = 60;

class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.idToken,
    required this.refreshToken,
    required this.accessExpiresAt,
  });

  final String accessToken;
  final String idToken;
  final String refreshToken;
  final DateTime accessExpiresAt;
}

/// Wrapper fino del SDK de Cognito (seam para tests). Lanza las
/// excepciones crudas del SDK; el repositorio las mapea.
abstract class CognitoGateway {
  Future<AuthTokens> signIn(String email, String password);
  Future<AuthTokens> refresh(String refreshToken);

  /// Responde el challenge `NEW_PASSWORD_REQUIRED` pendiente del último
  /// `signIn`.
  Future<AuthTokens> completeNewPassword(
    String newPassword, {
    Map<String, String>? attributes,
  });
  Future<void> signUp(String email, String password, Map<String, String> attrs);
  Future<void> confirmSignUp(String email, String code);
  Future<void> resendSignUpCode(String email);
}

/// Capacidad opcional del gateway: descartar el challenge pendiente
/// (`NEW_PASSWORD_REQUIRED`) al cerrar sesión.
abstract class PendingChallengeHolder {
  void clearPending();
}

/// Capacidad opcional del repositorio: qué pide el challenge pendiente.
abstract class NewPasswordChallengeInfo {
  /// El pool exige `name` para completar `NEW_PASSWORD_REQUIRED`.
  bool get newPasswordRequiresName;
}

/// El `signIn` del gateway recibió el challenge `NEW_PASSWORD_REQUIRED`.
class NewPasswordRequiredException implements Exception {
  const NewPasswordRequiredException([this.requiredAttributes = const []]);

  /// Atributos que el pool exige en el challenge (p. ej. `name`).
  final List<String> requiredAttributes;
}

/// Política del pool: >= 8 caracteres con mayúscula, minúscula, número y
/// símbolo.
bool meetsPasswordPolicy(String password) =>
    password.length >= 8 &&
    RegExp(r'[A-Z]').hasMatch(password) &&
    RegExp(r'[a-z]').hasMatch(password) &&
    RegExp(r'[0-9]').hasMatch(password) &&
    RegExp(r'[^A-Za-z0-9\s]').hasMatch(password);

/// Mapea cualquier excepción al enum propio de la UI.
AuthErrorCode mapCognitoException(Object error) {
  if (error is NewPasswordRequiredException ||
      error is CognitoUserNewPasswordRequiredException) {
    return AuthErrorCode.newPasswordRequired;
  }
  if (error is CognitoClientException) {
    switch (error.code) {
      case 'UserNotConfirmedException':
        return AuthErrorCode.userNotConfirmed;
      case 'CodeMismatchException':
        return AuthErrorCode.codeMismatch;
      case 'ExpiredCodeException':
        return AuthErrorCode.expiredCode;
      case 'LimitExceededException':
      case 'TooManyRequestsException':
      case 'TooManyFailedAttemptsException':
        return AuthErrorCode.limitExceeded;
      // UserNotFound == credenciales malas: no revela si el correo existe.
      case 'NotAuthorizedException':
      case 'UserNotFoundException':
      case 'PasswordResetRequiredException':
        return AuthErrorCode.invalidCredentials;
      case 'InvalidPasswordException':
        return AuthErrorCode.invalidPassword;
      case 'InvalidParameterException':
        return (error.message ?? '').toLowerCase().contains('password')
            ? AuthErrorCode.invalidPassword
            : AuthErrorCode.unknown;
      case 'NetworkError':
        return AuthErrorCode.network;
      default:
        return AuthErrorCode.unknown;
    }
  }
  if (error is SocketException || error is http.ClientException) {
    return AuthErrorCode.network;
  }
  return AuthErrorCode.unknown;
}

/// Gateway real sobre `amazon_cognito_identity_dart_2` (SRP).
class SdkCognitoGateway implements CognitoGateway, PendingChallengeHolder {
  SdkCognitoGateway({CognitoUserPool? pool}) : _pool = pool ?? _buildPool();

  final CognitoUserPool _pool;
  CognitoUser? _pendingUser;

  static CognitoUserPool _buildPool() {
    Env.validateCognito();
    return CognitoUserPool(
      Env.cognitoUserPoolId,
      Env.cognitoClientId,
      endpoint: 'https://cognito-idp.${Env.cognitoRegion}.amazonaws.com/',
    );
  }

  @override
  void clearPending() => _pendingUser = null;

  CognitoUser _user(String email) => CognitoUser(email.trim(), _pool);

  AuthTokens _tokens(CognitoUserSession session, {String? refreshFallback}) {
    final access = session.getAccessToken();
    return AuthTokens(
      accessToken: access.getJwtToken()!,
      idToken: session.getIdToken().getJwtToken()!,
      refreshToken:
          session.getRefreshToken()?.getToken() ?? refreshFallback ?? '',
      accessExpiresAt: DateTime.fromMillisecondsSinceEpoch(
        access.getExpiration() * 1000,
        isUtc: true,
      ),
    );
  }

  @override
  Future<AuthTokens> signIn(String email, String password) async {
    final user = _user(email);
    _pendingUser = null;
    try {
      final session = await user.authenticateUser(
        AuthenticationDetails(username: email.trim(), password: password),
      );
      if (session == null) {
        throw const AuthException(AuthErrorCode.unknown, 'sin sesión');
      }
      return _tokens(session);
    } on CognitoUserNewPasswordRequiredException catch (e) {
      _pendingUser = user;
      throw NewPasswordRequiredException([
        for (final a in e.requiredAttributes ?? const []) a.toString(),
      ]);
    } on CognitoUserConfirmationNecessaryException {
      throw CognitoClientException(
        'sin confirmar',
        code: 'UserNotConfirmedException',
      );
    } on CognitoUserException catch (e) {
      throw AuthException(AuthErrorCode.unknown, e.message);
    }
  }

  @override
  Future<AuthTokens> completeNewPassword(
    String newPassword, {
    Map<String, String>? attributes,
  }) async {
    final user = _pendingUser;
    if (user == null) {
      throw const AuthException(AuthErrorCode.unknown, 'sin challenge');
    }
    final session = await user.sendNewPasswordRequiredAnswer(
      newPassword,
      attributes,
    );
    if (session == null) {
      throw const AuthException(AuthErrorCode.unknown, 'sin sesión');
    }
    _pendingUser = null;
    return _tokens(session);
  }

  @override
  Future<AuthTokens> refresh(String refreshToken) async {
    final session = await _user(
      'refresh',
    ).refreshSession(CognitoRefreshToken(refreshToken));
    if (session == null) {
      throw const AuthException(AuthErrorCode.unknown, 'sin sesión');
    }
    return _tokens(session, refreshFallback: refreshToken);
  }

  @override
  Future<void> signUp(
    String email,
    String password,
    Map<String, String> attrs,
  ) async {
    await _pool.signUp(
      email.trim(),
      password,
      userAttributes: [
        AttributeArg(name: 'email', value: email.trim()),
        for (final e in attrs.entries)
          AttributeArg(name: e.key, value: e.value),
      ],
    );
  }

  @override
  Future<void> confirmSignUp(String email, String code) async {
    await _user(email).confirmRegistration(code.trim());
  }

  @override
  Future<void> resendSignUpCode(String email) async {
    await _user(email).resendConfirmationCode();
  }
}

/// Auth real contra el pool único (client `mobile`, sin secret). Los
/// tokens viven en `flutter_secure_storage`.
class CognitoAuthRepository
    implements AuthRepository, TokenRefresher, NewPasswordChallengeInfo {
  CognitoAuthRepository({
    CognitoGateway? gateway,
    FlutterSecureStorage? storage,
    DateTime Function()? clock,
  }) : _gateway = gateway ?? SdkCognitoGateway(),
       _storage = storage ?? const FlutterSecureStorage(),
       _clock = clock ?? DateTime.now;

  static const _kAccess = 'cp_access_token';
  static const _kId = 'cp_id_token';
  static const _kRefresh = 'cp_refresh_token';
  static const _kExpires = 'cp_access_expires_at';

  final CognitoGateway _gateway;
  final FlutterSecureStorage _storage;
  final DateTime Function() _clock;

  List<String> _pendingRequired = const [];

  @override
  bool get newPasswordRequiresName => _pendingRequired.contains('name');

  AuthException _wrap(Object e) => e is AuthException
      ? e
      : AuthException(mapCognitoException(e), _rawCode(e));

  String? _rawCode(Object e) => e is CognitoClientException ? e.code : null;

  Future<void> _save(AuthTokens t) async {
    await _storage.write(key: _kAccess, value: t.accessToken);
    await _storage.write(key: _kId, value: t.idToken);
    await _storage.write(key: _kRefresh, value: t.refreshToken);
    await _storage.write(
      key: _kExpires,
      value: (t.accessExpiresAt.millisecondsSinceEpoch ~/ 1000).toString(),
    );
  }

  Future<void> _clear() async {
    for (final k in [_kAccess, _kId, _kRefresh, _kExpires]) {
      await _storage.delete(key: k);
    }
  }

  @override
  Future<void> signUp(String email, String password, String name) async {
    if (!meetsPasswordPolicy(password)) {
      throw const AuthException(AuthErrorCode.invalidPassword);
    }
    try {
      await _gateway.signUp(email, password, {'name': name.trim()});
    } on Object catch (e) {
      // Neutral: igual que el éxito, no revela que el correo existe.
      if (_rawCode(e) == 'UsernameExistsException') return;
      throw _wrap(e);
    }
  }

  @override
  Future<void> confirmSignUp(String email, String code) async {
    try {
      await _gateway.confirmSignUp(email, code);
    } on Object catch (e) {
      // Neutral: correo inexistente se ve como código incorrecto.
      if (_rawCode(e) == 'UserNotFoundException') {
        throw const AuthException(AuthErrorCode.codeMismatch);
      }
      throw _wrap(e);
    }
  }

  @override
  Future<void> resendSignUpCode(String email) async {
    try {
      await _gateway.resendSignUpCode(email);
    } on Object catch (e) {
      if (_rawCode(e) == 'UserNotFoundException') return;
      throw _wrap(e);
    }
  }

  @override
  Future<void> signIn(String email, String password) async {
    final AuthTokens tokens;
    try {
      _pendingRequired = const [];
      tokens = await _gateway.signIn(email, password);
    } on Object catch (e) {
      if (e is NewPasswordRequiredException) {
        _pendingRequired = e.requiredAttributes;
      }
      throw _wrap(e);
    }
    await _save(tokens);
  }

  @override
  Future<void> completeNewPassword(String newPassword, {String? name}) async {
    if (!meetsPasswordPolicy(newPassword)) {
      throw const AuthException(AuthErrorCode.invalidPassword);
    }
    final AuthTokens tokens;
    try {
      final trimmed = name?.trim() ?? '';
      tokens = await _gateway.completeNewPassword(
        newPassword,
        attributes: trimmed.isEmpty ? null : {'name': trimmed},
      );
    } on Object catch (e) {
      throw _wrap(e);
    }
    await _save(tokens);
    _pendingRequired = const [];
  }

  @override
  Future<String?> currentAccessToken() async {
    final access = await _storage.read(key: _kAccess);
    if (access == null) return null;
    final expSeconds = int.tryParse(await _storage.read(key: _kExpires) ?? '');
    final nowSeconds = _clock().millisecondsSinceEpoch ~/ 1000;
    if (expSeconds != null &&
        expSeconds - nowSeconds >= accessTokenRefreshMarginSeconds) {
      return access;
    }
    return _refresh();
  }

  @override
  Future<void> forceRefresh() async {
    await _refresh();
  }

  Future<String?> _refresh() async {
    final refreshToken = await _storage.read(key: _kRefresh);
    if (refreshToken == null || refreshToken.isEmpty) {
      await _clear();
      return null;
    }
    try {
      final tokens = await _gateway.refresh(refreshToken);
      await _save(tokens);
      return tokens.accessToken;
    } on Object catch (e) {
      final error = _wrap(e);
      // Un corte de red no invalida la sesión; cualquier otro fallo sí.
      if (error.code != AuthErrorCode.network) await _clear();
      throw error;
    }
  }

  @override
  Future<void> signOut() async {
    // Sin revocar el refresh token: el SDK de Cognito para Dart no expone
    // `RevokeToken`; el token expira solo (ver nota en el PR de TASK-017).
    _pendingRequired = const [];
    final gateway = _gateway;
    if (gateway is PendingChallengeHolder) {
      (gateway as PendingChallengeHolder).clearPending();
    }
    await _clear();
  }
}
