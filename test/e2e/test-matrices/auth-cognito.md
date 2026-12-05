# Matriz de pruebas: capa de auth Cognito + URLs por entorno (TASK-016 / US-M12)

Alcance: solo la capa (`lib/core/auth/**`, `ApiClient`, `Env`). Sin pantallas (TASK-017). Todo con Cognito y red mockeados: sin red, sin pool real.
Estado: **escrita antes de que exista la rama de implementación**; los nombres de clases/constructores son los del issue (#3) más supuestos marcados con (S). Ajustar al código real antes de ejecutar.

Supuestos (S) a confirmar con mobile-flutter-dev:
- S1 `AuthRepository` + enum `AuthErrorCode` + `AuthException(code)` en `lib/core/auth/auth_repository.dart`.
- S2 `CognitoAuthRepository` recibe sus dependencias por constructor: `gateway` (`CognitoGateway`, envoltorio fino del SDK), `storage` (`FlutterSecureStorage`) y `clock` (`DateTime Function()`).
- S3 `ApiClient({httpClient, authRepository, authMode})` y `ApiClient` emite `SessionExpiredException` tras 401 doble.
- S4 `Env` expone funciones puras testeables: `Env.normalizeBaseUrl(String)`, `Env.resolveAuthMode(String requested, {required bool isRelease})`, `Env.validateCognito(...)`.
- S5 `DevBypassAuthRepository` sigue leyendo la clave `dev_auth_user_sub` de `SharedPreferencesAsync` (la siembra `integration_test/common/dev_auth.dart`).

## Matriz

| ID | Caso | Resultado esperado | Archivo |
|---|---|---|---|
| AUTH-01 | signIn SRP correcto | Guarda access/id/refresh en secure storage; `currentAccessToken()` devuelve el access token | `test/core/auth/cognito_auth_repository_test.dart` |
| AUTH-02 | signIn con contraseña incorrecta | `AuthException(invalidCredentials)`; nada en storage | idem |
| AUTH-03 | signIn usuario no confirmado | `AuthException(userNotConfirmed)` (la UI podrá ofrecer reenviar código) | idem |
| AUTH-04 | signIn sin red | `AuthException(network)` | idem |
| AUTH-05 | Excepción desconocida | `AuthException(unknown)`, sin filtrar el mensaje crudo | idem |
| AUTH-06 | Mapeo de excepciones Cognito: `NotAuthorizedException`/`UserNotFoundException`->invalidCredentials, `UserNotConfirmedException`->userNotConfirmed, `CodeMismatchException`->codeMismatch, `ExpiredCodeException`->expiredCode, `LimitExceededException`/`TooManyRequestsException`->limitExceeded, `InvalidPasswordException`->invalidPassword | Enum correcto por cada una | `test/core/auth/cognito_error_mapper_test.dart` |
| AUTH-07 | `UserNotFoundException` y contraseña mala dan el mismo código | No se filtra si el correo existe | idem |
| AUTH-08 | signUp manda `name` | El gateway recibe `name` como atributo (obligatorio del pool) y `email` | `cognito_auth_repository_test.dart` |
| AUTH-09 | signUp con `UsernameExistsException` | No lanza error distinguible del éxito (mensaje neutro) | idem |
| AUTH-10 | confirmSignUp / resendSignUpCode delegan y mapean errores (`codeMismatch`, `expiredCode`, `limitExceeded`) | Códigos del enum | idem |
| AUTH-11 | `currentAccessToken()` con token vigente (>60 s) | Devuelve el guardado, sin llamar a refresh | idem |
| AUTH-12 | `currentAccessToken()` con < 60 s de vida | Llama refresh una vez, guarda tokens nuevos, devuelve el nuevo | idem |
| AUTH-13 | Refresh falla (refresh token expirado/revocado) | `AuthException(invalidCredentials)` o sesión expirada; storage limpio | idem |
| AUTH-14 | Sin sesión (storage vacío) | `currentAccessToken()` devuelve null / lanza sesión expirada (según contrato) y no llama al gateway | idem |
| AUTH-15 | `signOut()` | Borra access, id y refresh de secure storage; luego `currentAccessToken()` sin sesión | idem |
| NET-01 | Modo `cognito`: request autenticada | Header `Authorization: Bearer <access token>`; es el access, nunca el id token | `test/core/network/api_client_auth_test.dart` |
| NET-02 | Modo `cognito` | No manda `X-Auth-User-Sub`, `X-Auth-User-Email` ni `X-Auth-User-Groups` | idem |
| NET-03 | Modo `dev-bypass` | Manda `X-Auth-User-Sub`; no manda `Authorization` | idem |
| NET-04 | Bearer en GET/POST/PATCH/DELETE | Presente en los cuatro verbos | idem |
| NET-05 | 401 en modo cognito | Pide token otra vez (refresh), reintenta **una** vez con token nuevo; devuelve el 2xx del reintento | idem |
| NET-06 | 401 persistente tras reintento | Exactamente 2 requests; emite "sesión expirada" | idem |
| NET-07 | 4xx distinto de 401 (403, 404) | Sin refresh ni reintento | idem |
| NET-08 | Sin token disponible | No manda `Authorization` vacío / lanza sesión expirada sin pegarle al backend | idem |
| PROF-01 | Tras login exitoso se llama `POST /auth/register-profile` con `email` | Una llamada con Bearer | `test/core/auth/register_profile_after_login_test.dart` |
| PROF-02 | 201 (nuevo) y 200 (ya existía) | Ambos se tratan como éxito (idempotente) | idem |
| PROF-03 | Login repetido 2 veces | Segunda llamada también OK, sin error ni duplicado en el cliente | idem |
| PROF-04 | register-profile falla con 5xx / red | No invalida la sesión ya iniciada; error propagado para reintento | idem |
| ENV-01 | Release + `AUTH_MODE=dev-bypass` | Se fuerza `cognito` | `test/core/config/env_test.dart` |
| ENV-02 | Debug + `dev-bypass` | Se respeta `dev-bypass` | idem |
| ENV-03 | Valor vacío/desconocido | `cognito` (falla cerrado) | idem |
| ENV-04 | Base URL: `https://x.mx/` -> `https://x.mx`; `http://localhost:8000/dev/` -> sin barra final | Sin `//passport` al resolver paths | idem + `api_client_auth_test.dart` |
| ENV-05 | Default local | `http://localhost:8000/dev` (ya no `/prod`) | idem |
| ENV-06 | URL prod sin `/prod`: `https://prod-coffeepassportbackend-api.tulipan.mx` | `.../passport` sin prefijo adicional | idem |
| ENV-07 | Modo cognito sin `COGNITO_USER_POOL_ID`/`COGNITO_CLIENT_ID` | Error claro al arrancar (mensaje nombra la variable faltante) | idem |
| ENV-08 | `COGNITO_REGION` sin definir | `us-east-1` | idem |

## Compatibilidad con las suites Patrol existentes (revisión estática)
Hallazgos al leer `main`; requieren acción de mobile-flutter-dev o mía antes de ejecutar:
1. Las 8 suites (`integration_test/*_flow_test.dart`) usan `seedDevLogin()` (clave `dev_auth_user_sub` en `SharedPreferencesAsync`) y `ApiClient()` sin parámetros. Tras TASK-016 deben compilarse con `--dart-define=AUTH_MODE=dev-bypass` y `DevBypassAuthRepository` debe seguir leyendo esa clave (S5); si cambia la clave, hay que actualizar `integration_test/common/dev_auth.dart`.
2. `registerTestUser()` arma la URL con `Env.apiBaseUrl` y manda `X-Auth-User-Sub` directo: sigue valiendo contra el backend local con `DEV_AUTH_BYPASS`.
3. El default de `API_BASE_URL` pasa de `/prod` a `/dev`: comentarios y ejemplos de `patrol.yaml` e `integration_test/passport_view_toggle_test.dart` mencionan `/prod` y deben actualizarse. Recordar que el backend local corre con `ENVIRONMENT=dev`.
4. `seedScan()` usa `ApiClient()` por defecto: si el constructor deja de tener default o el modo por defecto es `cognito`, hay que pasar el `DevBypassAuthRepository` desde el helper (cambio mío en `integration_test/common/dev_auth.dart` cuando se cierre la API).
5. Si `main.dart` ya no muestra `DevLoginScreen`, ninguna suite lo usa (se sembraba la clave para saltarla): sin impacto.
6. Los `test/**/repositories/*_test.dart` existentes construyen `ApiClient(authDatasource: DevAuthLocalDatasource())`; ese parámetro desaparece, lo ajusta mobile-flutter-dev (prevista en el issue).
7. Comando de ejecución de Patrol a documentar: `patrol test --dart-define=AUTH_MODE=dev-bypass` (+ `API_BASE_URL` si no es localhost).

## No cubierto (fuera de TASK-016)
Pantallas de login/registro/confirmación (TASK-017), recuperar contraseña (US-M13), login real contra el pool de prod (prueba manual del PR).
