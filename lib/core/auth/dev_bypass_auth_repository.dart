import 'package:shared_preferences/shared_preferences.dart';

import '../config/env.dart';
import 'auth_repository.dart';

/// Solo desarrollo/E2E, sin UI: el "access token" es el sub de prueba que
/// el `ApiClient` manda como `X-Auth-User-Sub` al backend local con
/// `DEV_AUTH_BYPASS=true`. Se elige únicamente con
/// `--dart-define=AUTH_MODE=dev-bypass` y se ignora en release (ver
/// `Env.resolveAuthMode`). El sub sale de `shared_preferences` (clave
/// [devAuthSubKey], que siembra QA) o de `DEV_AUTH_SUB`.
class DevBypassAuthRepository implements AuthRepository {
  DevBypassAuthRepository({
    SharedPreferencesAsync? preferences,
    String? fallbackSub,
  }) : _preferences = preferences ?? SharedPreferencesAsync(),
       _fallbackSub = fallbackSub ?? Env.devAuthSub;

  /// Clave que siembra QA (`integration_test/common/dev_auth.dart`).
  static const String devAuthSubKey = 'dev_auth_user_sub';

  final SharedPreferencesAsync _preferences;
  final String _fallbackSub;

  @override
  Future<String?> currentAccessToken() async {
    final saved = await _preferences.getString(devAuthSubKey);
    if (saved == null || saved.trim().isEmpty) return _fallbackSub;
    return saved;
  }

  @override
  Future<void> signOut() => _preferences.remove(devAuthSubKey);

  static Never _unsupported() => throw UnsupportedError(
    'AUTH_MODE=dev-bypass no tiene registro/login: usa Cognito.',
  );

  @override
  Future<void> signUp(String email, String password, String name) async =>
      _unsupported();

  @override
  Future<void> confirmSignUp(String email, String code) async => _unsupported();

  @override
  Future<void> resendSignUpCode(String email) async => _unsupported();

  @override
  Future<void> signIn(String email, String password) async => _unsupported();

  @override
  Future<void> completeNewPassword(String newPassword, {String? name}) async =>
      _unsupported();
}
