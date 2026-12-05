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

---

# Ampliación TASK-017 / US-M12: pantallas de auth

Alcance: pantallas de login, registro, verificación y contraseña nueva, más el post-login (`AuthSession`) y el manejo central de sesión expirada. Widget tests con la capa de auth mockeada (fakes a mano, sin mocktail: no está en `pubspec.yaml`); sin red ni pool real. Ejecución: `flutter test test/features/auth test/core/auth`.
Estado: **escrita antes de que exista el código de las pantallas** (la rama `feat/TASK-017-auth-screens` apuntaba aún a `main` al escribirla). Nombres marcados (S) a confirmar con mobile-flutter-dev y ajustar antes de ejecutar.

Supuestos (S):
- S6 Clases en `lib/features/auth/presentation/screens/`: `LoginScreen`, `SignUpScreen`, `VerifyCodeScreen`, `NewPasswordScreen`; cada una recibe `authSession` (`AuthSession`) y callbacks `onAuthenticated` / navegación por `Navigator`.
- S7 `Key`s estables: `auth_email`, `auth_password`, `auth_name`, `auth_code`, `auth_new_password`, `auth_submit`, `auth_error`, `auth_resend`, `auth_goto_signup`, `auth_policy_length|upper|lower|number|symbol` (cada requisito de la política).
- S8 `AuthSession` gana `completeNewPassword(email, newPassword)` (llama a `authRepository.completeNewPassword` y luego `registerProfile`) y `signOut()`.
- S9 La sesión expirada se centraliza en un widget/guardia raíz que escucha `SessionExpiredException` (p. ej. `AuthGate` o un `ValueNotifier`/stream en `AuthSession`) y navega a `LoginScreen`; para el test se expone un método `AuthSession.notifySessionExpired()` o equivalente (S).

| ID | Caso | Resultado esperado | Archivo |
|---|---|---|---|
| SCR-01 | Login ok | `signIn` + `register-profile` con el correo; se invoca `onAuthenticated` | `test/features/auth/login_screen_test.dart` |
| SCR-02 | Login con `invalidCredentials` | Mensaje genérico es-MX en `auth_error`; no revela si el correo existe; sigue en login | idem |
| SCR-03 | Login con `network` y con `unknown` | Mensaje de conexión / genérico, sin texto crudo de la excepción | idem |
| SCR-04 | Login con `userNotConfirmed` | Navega a `VerifyCodeScreen` con el correo prellenado | idem |
| SCR-05 | Login con `newPasswordRequired` | Navega a `NewPasswordScreen` con el correo (contraseña temporal NO se muestra) | idem |
| SCR-06 | Campos vacíos / correo sin formato | No llama a `signIn`; muestra validación de formulario | idem |
| SCR-07 | Botón con petición en curso | Deshabilitado + indicador; doble toque no duplica `signIn` | idem |
| SCR-08 | Login ok pero `register-profile` 5xx | Muestra error de reintento; sesión Cognito queda iniciada; reintento llama solo a `register-profile` | idem |
| SCR-09 | Contraseña oculta por defecto | `obscureText` true en `auth_password` | idem |
| REG-01 | Registro con `name`, correo y contraseña | `signUp(email, password, name)` con `name` recortado; navega a verificación | `test/features/auth/sign_up_screen_test.dart` |
| REG-02 | `name` vacío | No llama a `signUp` (atributo obligatorio del pool) | idem |
| REG-03 | Contraseña que incumple política | No llama a `signUp`; muestra la política | idem |
| REG-04 | `signUp` con `invalidPassword` del pool | Mensaje de política; permanece en registro | idem |
| REG-05 | Correo ya registrado (el repo no lanza) | Mismo flujo que éxito: pantalla de verificación, mensaje neutro | idem |
| VER-01 | Código correcto | `confirmSignUp(email, code)`; vuelve a login con aviso "cuenta confirmada" | `test/features/auth/verify_code_screen_test.dart` |
| VER-02 | `codeMismatch` | Mensaje "código incorrecto"; el campo conserva foco/permite reintento | idem |
| VER-03 | `expiredCode` | Mensaje "código vencido" + ofrece reenviar | idem |
| VER-04 | Reenviar código | `resendSignUpCode(email)` una vez; confirmación visible | idem |
| VER-05 | Reenviar con `limitExceeded` | Mensaje de "espera un momento"; no crashea | idem |
| VER-06 | Reenvío con enfriamiento | Botón deshabilitado durante el cooldown (si el diseño lo define; si no, N/A) | idem |
| VER-07 | Código vacío / no numérico / longitud != 6 | No llama a `confirmSignUp` | idem |
| PWD-01 | Validación en vivo | Al teclear cada requisito (>=8, mayúscula, minúscula, número, símbolo) pasa a cumplido individualmente sin pulsar enviar | `test/features/auth/new_password_screen_test.dart` |
| PWD-02 | Contraseña que no cumple | `auth_submit` deshabilitado / no llama a `completeNewPassword` | idem |
| PWD-03 | Contraseña válida | `AuthSession.completeNewPassword(email, pwd)` una vez; `onAuthenticated` | idem |
| PWD-04 | Confirmación distinta | Error "no coinciden" (si hay campo de confirmación; si no, N/A) | idem |
| PWD-05 | `completeNewPassword` lanza `invalidPassword` del pool | Mensaje de política, permanece en pantalla | idem |
| PWD-06 | Challenge expirado / error de red | Mensaje y opción de volver al login | idem |
| SES-01 | `AuthSession.signIn` normal | `register-profile` una vez (ya cubierto por PROF-01; se mantiene) | `test/core/auth/auth_session_test.dart` |
| SES-02 | `AuthSession.completeNewPassword` | Tras completar el challenge llama `POST /auth/register-profile` con el correo y Bearer (hoy no lo hace: pendiente del PR #5) | idem |
| SES-03 | `completeNewPassword` con `register-profile` 5xx | Sesión queda iniciada; error propagado; reintentable | idem |
| SES-04 | `signOut` | Borra tokens, limpia `_pendingUser` (un `completeNewPassword` posterior falla sin challenge) y, si se implementa, revoca el refresh token | idem + `cognito_auth_repository_test.dart` |
| SES-05 | Tras `signOut` `currentAccessToken()` | `null`; la UI vuelve a `LoginScreen` | `test/features/auth/session_expired_test.dart` |
| EXP-01 | Cualquier llamada de la app lanza `SessionExpiredException` | Navegación centralizada a `LoginScreen` y se limpia el stack (back no regresa a la app) | idem |
| EXP-02 | Dos pantallas lanzan expirada a la vez | Una sola navegación a login (sin duplicar rutas) | idem |
| EXP-03 | Mensaje al volver | Aviso "tu sesión expiró" visible en login | idem |
| EXP-04 | Tras volver a loguearse | Se entra a la app normal; estado anterior no filtra datos del usuario previo | idem |

## Compatibilidad Patrol con `--dart-define=AUTH_MODE=dev-bypass` (revisión estática, rama TASK-017 = main)
Resultado: **las 8 suites compilan contra el API actual**, con riesgos a vigilar al implementar TASK-017:
1. `DevBypassAuthRepository` lee la clave `dev_auth_user_sub` vía `DevAuthLocalDatasource`. El issue pide **borrar** `dev_auth_local_datasource.dart`: si se borra, el repo debe leer la clave directo de `SharedPreferencesAsync` con el mismo nombre; si no, `seedDevLogin()` (`integration_test/common/dev_auth.dart`) no tendrá efecto y todas las suites caerán a `Env.devAuthSub` (mismo sub para todos: rompe aislamiento y `shop_reviews_flow_test`, que usa dos usuarios).
2. `seedScan()` usa `ApiClient()` -> `createAuthRepository()` según `Env.authMode`: sin `--dart-define=AUTH_MODE=dev-bypass` instancia `CognitoAuthRepository` real. Debe correrse siempre con el define. Propuesta mía: que `seedScan` pase `authRepository: DevBypassAuthRepository()` explícito para no depender del define.
3. `main.dart` en modo cognito sin sesión muestra solo un texto; con TASK-017 pasará a `LoginScreen`. En `dev-bypass` debe seguir entrando directo a las pestañas (`_AppRoot`): las 8 suites asumen que no hay pantalla de login. No debe añadirse ninguna pantalla intermedia (splash/bienvenida) en dev-bypass.
4. Un `Env.authMode` por default `cognito` + las pruebas de integración ejecutadas sin define fallarían con error de `COGNITO_USER_POOL_ID`: documentar el comando `patrol test --dart-define=AUTH_MODE=dev-bypass [--dart-define=API_BASE_URL=http://10.0.2.2:8000/dev]`.
5. Comentarios/defaults con `/prod` a cambiar a `/dev`: `patrol.yaml` L20-29, `integration_test/passport_view_toggle_test.dart` L21-22, `integration_test/common/test_fixtures.dart` L15-25 (y cabeceras de `diary_flow_test.dart` L6 y `lab_flow_test.dart` L7). Los edito yo (solo comentarios/fixtures de test) cuando mobile-flutter-dev confirme, salvo `patrol.yaml` que es de configuración compartida.
6. Cabecera y comentarios de `dev_auth.dart` mencionan `DevAuthLocalDatasource`/`DevLoginScreen`: actualizar al borrarlos.
