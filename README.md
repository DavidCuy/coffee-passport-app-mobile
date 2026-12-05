# coffee_passport_app

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Configuración por `--dart-define`

| Variable | Default | Notas |
|---|---|---|
| `API_BASE_URL` | `http://localhost:8000/dev` | Backend local (`ENVIRONMENT=dev`). Se normaliza la barra final. |
| `COGNITO_USER_POOL_ID` | (vacío) | Obligatoria en modo `cognito`. Valor real en SSM `/prod/coffeepassportbackend/cognito/*`. |
| `COGNITO_CLIENT_ID` | (vacío) | Client `mobile` (sin secret). Obligatoria en modo `cognito`. |
| `COGNITO_REGION` | `us-east-1` | |
| `AUTH_MODE` | `cognito` | `dev-bypass` manda `X-Auth-User-Sub` al backend local con `DEV_AUTH_BYPASS=true`. **Se ignora en release.** |
| `DEV_AUTH_SUB` | `dev-user-local` | Sub que usa `dev-bypass` si no hay uno guardado. |

Local sin Cognito:

```
flutter run --dart-define=AUTH_MODE=dev-bypass
```

Prod (la URL pública va sin `/prod`; nginx lo agrega):

```
flutter build apk \
  --dart-define=API_BASE_URL=https://prod-coffeepassportbackend-api.tulipan.mx \
  --dart-define=COGNITO_USER_POOL_ID=<pool> \
  --dart-define=COGNITO_CLIENT_ID=<client mobile>
```

Los ids del pool/client nunca se hardcodean en el código.

## Pruebas E2E (Patrol)

Las suites de `integration_test/` corren contra el backend local
(`ENVIRONMENT=dev`, prefijo `/dev`) en modo `dev-bypass` (sin pantallas de
acceso):

```
patrol test --dart-define=AUTH_MODE=dev-bypass
# emulador Android:
patrol test --dart-define=AUTH_MODE=dev-bypass --dart-define=API_BASE_URL=http://10.0.2.2:8000/dev
```

## Probar el login contra prod en Chrome

Lee los ids de SSM (`/prod/coffeepassportbackend/cognito/user_pool_id` y
`/prod/coffeepassportbackend/cognito/mobile_client_id`) sin pegarlos en
ningún archivo versionado y ejecuta:

```
flutter run -d chrome \
  --dart-define=API_BASE_URL=https://prod-coffeepassportbackend-api.tulipan.mx \
  --dart-define=COGNITO_USER_POOL_ID=<user_pool_id> \
  --dart-define=COGNITO_CLIENT_ID=<mobile_client_id> \
  --dart-define=COGNITO_REGION=us-east-1
```
