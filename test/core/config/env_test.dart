// ENV-01..08. Supuesto S4: funciones puras en Env (los const de
// String.fromEnvironment no se pueden variar dentro del test).
import 'package:coffee_passport_app/core/config/env.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AUTH_MODE', () {
    test('ENV-01 release fuerza cognito aunque pidan dev-bypass', () {
      expect(Env.resolveAuthMode('dev-bypass', isRelease: true), 'cognito');
    });
    test('ENV-02 debug respeta dev-bypass', () {
      expect(Env.resolveAuthMode('dev-bypass', isRelease: false), 'dev-bypass');
    });
    test('ENV-03 vacío o desconocido cae a cognito', () {
      expect(Env.resolveAuthMode('', isRelease: false), 'cognito');
      expect(Env.resolveAuthMode('foo', isRelease: false), 'cognito');
    });
  });

  group('base URL', () {
    test('ENV-04 quita barras finales', () {
      expect(Env.normalizeBaseUrl('https://x.mx/'), 'https://x.mx');
      expect(Env.normalizeBaseUrl('http://localhost:8000/dev/'),
          'http://localhost:8000/dev');
      expect(Env.normalizeBaseUrl('http://localhost:8000/dev//'),
          'http://localhost:8000/dev');
    });
    test('ENV-05 default local es /dev', () {
      expect(Env.defaultApiBaseUrl, 'http://localhost:8000/dev');
    });
    test('ENV-06 prod sin /prod', () {
      const prod = 'https://prod-coffeepassportbackend-api.tulipan.mx';
      expect(Env.normalizeBaseUrl('$prod/'), prod);
      expect(Env.normalizeBaseUrl(prod).endsWith('/prod'), isFalse);
    });
  });

  group('Cognito', () {
    test('ENV-07 faltan IDs en modo cognito: error nombra la variable', () {
      expect(
        () => Env.validateCognito(userPoolId: '', clientId: 'c', region: 'us-east-1'),
        throwsA(predicate((e) => e.toString().contains('COGNITO_USER_POOL_ID'))),
      );
      expect(
        () => Env.validateCognito(userPoolId: 'p', clientId: '', region: 'us-east-1'),
        throwsA(predicate((e) => e.toString().contains('COGNITO_CLIENT_ID'))),
      );
    });
    test('ENV-08 región por defecto us-east-1', () {
      expect(Env.cognitoRegion, 'us-east-1');
    });
  });
}
