// AUTH-01..05, 08..15. Cognito mockeado vía el seam `CognitoGateway` (S2).
// Sin red ni pool real. Storage: mock de flutter_secure_storage.
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/core/auth/cognito_auth_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeGateway implements CognitoGateway {
  Object? signInError;
  Object? refreshError;
  Object? signUpError;
  int refreshCalls = 0;
  int signInCalls = 0;
  Map<String, String>? lastSignUpAttrs;
  String lastConfirm = '';

  AuthTokens next = AuthTokens(
    accessToken: 'access-1',
    idToken: 'id-1',
    refreshToken: 'refresh-1',
    accessExpiresAt: DateTime.utc(2026, 1, 1, 12),
  );

  @override
  Future<AuthTokens> signIn(String email, String password) async {
    signInCalls++;
    if (signInError != null) throw signInError!;
    return next;
  }

  @override
  Future<AuthTokens> refresh(String refreshToken) async {
    refreshCalls++;
    if (refreshError != null) throw refreshError!;
    return AuthTokens(
      accessToken: 'access-2',
      idToken: 'id-2',
      refreshToken: refreshToken,
      accessExpiresAt: DateTime.utc(2026, 1, 1, 13),
    );
  }

  @override
  Future<AuthTokens> completeNewPassword(String newPassword, {Map<String, String>? attributes}) async => next;

  @override
  Future<void> signUp(String email, String password, Map<String, String> attrs) async {
    lastSignUpAttrs = {'email': email, ...attrs};
    if (signUpError != null) throw signUpError!;
  }

  @override
  Future<void> confirmSignUp(String email, String code) async {
    lastConfirm = '$email:$code';
    if (signUpError != null) throw signUpError!;
  }

  @override
  Future<void> resendSignUpCode(String email) async {
    if (signUpError != null) throw signUpError!;
  }
}

CognitoClientException cognitoEx(String code) =>
    CognitoClientException('x', code: code);

void main() {
  late FakeGateway gateway;
  late FlutterSecureStorage storage;
  late DateTime now;
  late CognitoAuthRepository repo;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    storage = const FlutterSecureStorage();
    gateway = FakeGateway();
    now = DateTime.utc(2026, 1, 1, 11); // 1 h antes de expirar
    repo = CognitoAuthRepository(
      gateway: gateway,
      storage: storage,
      clock: () => now,
    );
  });

  test('AUTH-01 signIn guarda los tres tokens y expone el access token', () async {
    await repo.signIn('a@b.mx', 'Pass123!');
    final all = await storage.readAll();
    expect(all.values, containsAll(['access-1', 'id-1', 'refresh-1']));
    expect(await repo.currentAccessToken(), 'access-1');
  });

  for (final c in {
    'NotAuthorizedException': AuthErrorCode.invalidCredentials,
    'UserNotConfirmedException': AuthErrorCode.userNotConfirmed,
  }.entries) {
    test('AUTH-02/03 signIn ${c.key} -> ${c.value}, sin tokens guardados', () async {
      gateway.signInError = cognitoEx(c.key);
      await expectLater(
        repo.signIn('a@b.mx', 'x'),
        throwsA(isA<AuthException>().having((e) => e.code, 'code', c.value)),
      );
      expect(await storage.readAll(), isEmpty);
    });
  }

  test('AUTH-08 signUp envía name y email', () async {
    await repo.signUp('a@b.mx', 'Pass123!', 'Ana');
    expect(gateway.lastSignUpAttrs, containsPair('name', 'Ana'));
    expect(gateway.lastSignUpAttrs, containsPair('email', 'a@b.mx'));
  });

  test('AUTH-09 UsernameExistsException no se distingue del éxito', () async {
    gateway.signUpError = cognitoEx('UsernameExistsException');
    await expectLater(repo.signUp('a@b.mx', 'Pass123!', 'Ana'), completes);
  });

  for (final c in {
    'CodeMismatchException': AuthErrorCode.codeMismatch,
    'ExpiredCodeException': AuthErrorCode.expiredCode,
    'LimitExceededException': AuthErrorCode.limitExceeded,
  }.entries) {
    test('AUTH-10 confirmSignUp ${c.key} -> ${c.value}', () async {
      gateway.signUpError = cognitoEx(c.key);
      await expectLater(
        repo.confirmSignUp('a@b.mx', '123456'),
        throwsA(isA<AuthException>().having((e) => e.code, 'code', c.value)),
      );
    });
  }

  test('AUTH-10 resendSignUpCode mapea LimitExceeded', () async {
    gateway.signUpError = cognitoEx('LimitExceededException');
    await expectLater(
      repo.resendSignUpCode('a@b.mx'),
      throwsA(isA<AuthException>()
          .having((e) => e.code, 'code', AuthErrorCode.limitExceeded)),
    );
  });

  test('AUTH-11 token vigente no refresca', () async {
    await repo.signIn('a@b.mx', 'Pass123!');
    await repo.currentAccessToken();
    expect(gateway.refreshCalls, 0);
  });

  test('AUTH-12 con <60 s de vida refresca una vez y guarda el nuevo', () async {
    await repo.signIn('a@b.mx', 'Pass123!');
    now = DateTime.utc(2026, 1, 1, 11, 59, 30); // faltan 30 s
    expect(await repo.currentAccessToken(), 'access-2');
    expect(gateway.refreshCalls, 1);
    expect((await storage.readAll()).values, contains('access-2'));
  });

  test('AUTH-13 refresh fallido limpia la sesión', () async {
    await repo.signIn('a@b.mx', 'Pass123!');
    now = DateTime.utc(2026, 1, 1, 11, 59, 30);
    gateway.refreshError = cognitoEx('NotAuthorizedException');
    await expectLater(repo.currentAccessToken(), throwsA(isA<AuthException>()));
    expect(await storage.readAll(), isEmpty);
  });

  test('AUTH-14 sin sesión no llama al gateway', () async {
    expect(await repo.currentAccessToken(), isNull);
    expect(gateway.refreshCalls, 0);
    expect(gateway.signInCalls, 0);
  });

  test('AUTH-15 signOut borra el secure storage', () async {
    await repo.signIn('a@b.mx', 'Pass123!');
    await repo.signOut();
    expect(await storage.readAll(), isEmpty);
    expect(await repo.currentAccessToken(), isNull);
  });
}
