// Challenge NEW_PASSWORD_REQUIRED y política de contraseña del pool.
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/core/auth/cognito_auth_repository.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

class _Gateway implements CognitoGateway {
  String? completedWith;
  Map<String, String>? completedAttrs;
  List<String> required = const [];
  final tokens = AuthTokens(
    accessToken: 'access-n',
    idToken: 'id-n',
    refreshToken: 'refresh-n',
    accessExpiresAt: DateTime.utc(2030),
  );

  @override
  Future<AuthTokens> signIn(String email, String password) async =>
      throw NewPasswordRequiredException(required);

  @override
  Future<AuthTokens> completeNewPassword(String newPassword, {Map<String, String>? attributes}) async {
    completedWith = newPassword;
    completedAttrs = attributes;
    return tokens;
  }

  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late _Gateway gateway;
  late FlutterSecureStorage storage;
  late CognitoAuthRepository repo;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    storage = const FlutterSecureStorage();
    gateway = _Gateway();
    repo = CognitoAuthRepository(
      gateway: gateway,
      storage: storage,
      clock: () => DateTime.utc(2026),
    );
  });

  test('signIn con contraseña temporal -> newPasswordRequired, sin tokens', () async {
    await expectLater(
      repo.signIn('a@b.mx', 'Temp123!'),
      throwsA(isA<AuthException>().having(
        (e) => e.code, 'code', AuthErrorCode.newPasswordRequired)),
    );
    expect(await storage.readAll(), isEmpty);
  });

  test('challenge con requiredAttributes [name] -> pide name y lo envía', () async {
    gateway.required = ['name'];
    await expectLater(repo.signIn('a@b.mx', 'Temp123!'), throwsA(isA<AuthException>()));
    expect(repo.newPasswordRequiresName, isTrue);
    await repo.completeNewPassword('Nueva123!', name: '  David Cuy ');
    expect(gateway.completedAttrs, {'name': 'David Cuy'});
    expect(repo.newPasswordRequiresName, isFalse);
  });

  test('challenge sin name requerido -> no pide ni envía atributos', () async {
    await expectLater(repo.signIn('a@b.mx', 'Temp123!'), throwsA(isA<AuthException>()));
    expect(repo.newPasswordRequiresName, isFalse);
    await repo.completeNewPassword('Nueva123!');
    expect(gateway.completedAttrs, isNull);
  });

  test('completeNewPassword termina el login y guarda tokens', () async {
    await repo.completeNewPassword('Nueva123!');
    expect(gateway.completedWith, 'Nueva123!');
    expect(await repo.currentAccessToken(), 'access-n');
  });

  for (final bad in ['Ab1!', 'sinmayuscula1!', 'SINMINUSCULA1!', 'SinNumero!!', 'SinSimbolo12']) {
    test('completeNewPassword rechaza "$bad" sin llamar a Cognito', () async {
      await expectLater(
        repo.completeNewPassword(bad),
        throwsA(isA<AuthException>().having(
          (e) => e.code, 'code', AuthErrorCode.invalidPassword)),
      );
      expect(gateway.completedWith, isNull);
    });
  }

  test('signUp aplica la misma política', () async {
    await expectLater(
      repo.signUp('a@b.mx', 'corta', 'Ana'),
      throwsA(isA<AuthException>().having(
        (e) => e.code, 'code', AuthErrorCode.invalidPassword)),
    );
  });

  test('meetsPasswordPolicy', () {
    expect(meetsPasswordPolicy('Nueva123!'), isTrue);
    expect(meetsPasswordPolicy('nueva123!'), isFalse);
  });
}
