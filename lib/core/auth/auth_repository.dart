/// Causas de fallo de auth que la UI traduce a copy es-MX. Ninguna
/// revela si un correo existe (Cognito corre con
/// `prevent_user_existence_errors`).
enum AuthErrorCode {
  userNotConfirmed,
  codeMismatch,
  expiredCode,
  limitExceeded,
  invalidCredentials,
  invalidPassword,

  /// El login con contraseña temporal exige elegir una nueva
  /// (challenge `NEW_PASSWORD_REQUIRED`): llamar a `completeNewPassword`.
  newPasswordRequired,
  network,
  unknown,
}

class AuthException implements Exception {
  const AuthException(this.code, [this.detail]);

  final AuthErrorCode code;

  /// Detalle técnico para logs; no mostrar al usuario.
  final String? detail;

  @override
  String toString() =>
      'AuthException($code${detail == null ? '' : ': $detail'})';
}

/// Contrato de autenticación (capa de dominio). La UI y el `ApiClient`
/// dependen solo de esta interfaz.
abstract class AuthRepository {
  /// Crea la cuenta. `name` es atributo obligatorio del pool. Si el
  /// correo ya existe NO lanza error (mensaje neutro: "revisa tu correo").
  Future<void> signUp(String email, String password, String name);

  Future<void> confirmSignUp(String email, String code);

  Future<void> resendSignUpCode(String email);

  /// Login SRP. Lanza [AuthException] (p. ej. `userNotConfirmed`). Con
  /// contraseña temporal lanza `AuthErrorCode.newPasswordRequired` y deja
  /// el challenge pendiente para [completeNewPassword].
  Future<void> signIn(String email, String password);

  /// Termina el login pendiente tras `newPasswordRequired` y guarda los
  /// tokens. Valida la política del pool (>= 8, mayúscula, minúscula,
  /// número y símbolo) y lanza `invalidPassword` si no cumple.
  ///
  /// [name]: algunos usuarios creados por admin no lo tienen y el pool lo
  /// exige en el challenge.
  Future<void> completeNewPassword(String newPassword, {String? name});

  /// Access token vigente (refresca si faltan < 60 s para expirar), o
  /// `null` si no hay sesión. En `dev-bypass` devuelve el sub de prueba.
  Future<String?> currentAccessToken();

  Future<void> signOut();
}

/// Capacidad opcional: forzar un refresh (reintento tras un 401).
abstract class TokenRefresher {
  Future<void> forceRefresh();
}
