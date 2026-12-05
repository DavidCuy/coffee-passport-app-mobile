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

  Future<void> signIn(String email, String password) async {
    await authRepository.signIn(email, password);
    await registerProfile(email);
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
