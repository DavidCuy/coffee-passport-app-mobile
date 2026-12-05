import 'package:flutter/foundation.dart';

/// Configuración de entorno de la app, toda por `--dart-define`.
///
/// Local (backend en `docker-compose.local.yml`, `ENVIRONMENT=dev`):
/// ```
/// flutter run --dart-define=AUTH_MODE=dev-bypass
/// ```
/// Prod (Cognito real, URL pública sin `/prod`, nginx lo agrega):
/// ```
/// flutter build apk \
///   --dart-define=API_BASE_URL=https://prod-coffeepassportbackend-api.tulipan.mx \
///   --dart-define=COGNITO_USER_POOL_ID=<id del pool> \
///   --dart-define=COGNITO_CLIENT_ID=<id del client "mobile">
/// ```
/// Los ids reales viven en SSM `/prod/coffeepassportbackend/cognito/*`;
/// nunca se hardcodean en el código.
class Env {
  const Env._();

  /// Backend local (corre con `ENVIRONMENT=dev`, por eso el prefijo `/dev`).
  static const String defaultApiBaseUrl = 'http://localhost:8000/dev';

  static const String _rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: defaultApiBaseUrl,
  );

  /// URL base del backend, sin barra final (evita `//passport`).
  static String get apiBaseUrl => normalizeBaseUrl(_rawApiBaseUrl);

  static const String cognitoUserPoolId = String.fromEnvironment(
    'COGNITO_USER_POOL_ID',
  );
  static const String cognitoClientId = String.fromEnvironment(
    'COGNITO_CLIENT_ID',
  );
  static const String cognitoRegion = String.fromEnvironment(
    'COGNITO_REGION',
    defaultValue: 'us-east-1',
  );

  /// Sub que manda el modo `dev-bypass` si no hay uno guardado.
  static const String devAuthSub = String.fromEnvironment(
    'DEV_AUTH_SUB',
    defaultValue: 'dev-user-local',
  );

  static const String modeCognito = 'cognito';
  static const String modeDevBypass = 'dev-bypass';

  static const String _rawAuthMode = String.fromEnvironment(
    'AUTH_MODE',
    defaultValue: modeCognito,
  );

  /// Modo efectivo: `dev-bypass` se ignora en release.
  static String get authMode =>
      resolveAuthMode(_rawAuthMode, isRelease: kReleaseMode);

  /// `dev-bypass` solo se respeta fuera de release; cualquier otro valor
  /// (o release) resuelve a `cognito`.
  static String resolveAuthMode(String requested, {required bool isRelease}) {
    if (!isRelease && requested.trim().toLowerCase() == modeDevBypass) {
      return modeDevBypass;
    }
    return modeCognito;
  }

  /// Quita barras finales de [url] para poder concatenar `/ruta`.
  static String normalizeBaseUrl(String url) {
    var result = url.trim();
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

  /// Lanza [StateError] con un mensaje claro si falta config de Cognito.
  static void validateCognito({
    String userPoolId = cognitoUserPoolId,
    String clientId = cognitoClientId,
    String region = cognitoRegion,
  }) {
    final missing = <String>[
      if (userPoolId.isEmpty) 'COGNITO_USER_POOL_ID',
      if (clientId.isEmpty) 'COGNITO_CLIENT_ID',
      if (region.isEmpty) 'COGNITO_REGION',
    ];
    if (missing.isNotEmpty) {
      throw StateError(
        'Falta configuración de Cognito: ${missing.join(', ')}. '
        'Pásala con --dart-define (o usa --dart-define=AUTH_MODE=dev-bypass '
        'contra el backend local, solo fuera de release).',
      );
    }
  }
}
