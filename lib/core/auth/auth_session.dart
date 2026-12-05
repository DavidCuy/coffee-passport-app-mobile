import '../network/api_client.dart';
import 'auth_repository.dart';

/// Login completo: SRP + `POST /auth/register-profile` (idempotente,
/// 201 al crear / 200 si ya existía). Si el registro falla (5xx) la
/// sesión de Cognito queda iniciada y el error se propaga para que la
/// UI reintente solo el registro.
class AuthSession {
  AuthSession({required this.authRepository, required this.apiClient});

  final AuthRepository authRepository;
  final ApiClient apiClient;

  /// La contraseña nueva ya se aceptó en Cognito pero `register-profile`
  /// falló: el reintento solo debe repetir el registro (el challenge ya
  /// no existe).
  bool _newPasswordDone = false;

  Future<void> signIn(String email, String password) async {
    _newPasswordDone = false;
    await authRepository.signIn(email, password);
    await registerProfile(email);
  }

  /// Termina el primer login con contraseña temporal
  /// (`AuthErrorCode.newPasswordRequired`) y pasa por el mismo
  /// post-login que [signIn]: `register-profile`.
  Future<void> completeNewPassword(
    String email,
    String newPassword, {
    String? name,
  }) async {
    if (!_newPasswordDone) {
      await authRepository.completeNewPassword(newPassword, name: name);
      _newPasswordDone = true;
    }
    await registerProfile(email);
    _newPasswordDone = false;
  }

  /// Cierra sesión: borra tokens y cualquier challenge pendiente.
  Future<void> signOut() {
    _newPasswordDone = false;
    return authRepository.signOut();
  }

  Future<void> registerProfile(String email) async {
    final response = await apiClient.post(
      '/auth/register-profile',
      body: {'email': email.trim()},
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw ApiException(
        'No se pudo registrar el perfil',
        statusCode: response.statusCode,
      );
    }
  }
}
