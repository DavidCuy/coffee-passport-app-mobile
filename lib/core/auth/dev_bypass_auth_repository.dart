import '../config/env.dart';
import 'auth_repository.dart';
import 'dev_auth_local_datasource.dart';

/// Solo desarrollo/E2E, sin UI: el "access token" es el sub de prueba que
/// el `ApiClient` manda como `X-Auth-User-Sub` al backend local con
/// `DEV_AUTH_BYPASS=true`. Se elige únicamente con
/// `--dart-define=AUTH_MODE=dev-bypass` y se ignora en release (ver
/// `Env.resolveAuthMode`). El sub sale de `shared_preferences` (clave
/// `dev_auth_user_sub`, que siembra QA) o de `DEV_AUTH_SUB`.
class DevBypassAuthRepository implements AuthRepository {
  DevBypassAuthRepository({
    DevAuthLocalDatasource? datasource,
    String? fallbackSub,
  }) : _datasource = datasource ?? DevAuthLocalDatasource(),
       _fallbackSub = fallbackSub ?? Env.devAuthSub;

  final DevAuthLocalDatasource _datasource;
  final String _fallbackSub;

  @override
  Future<String?> currentAccessToken() async =>
      await _datasource.getDevSub() ?? _fallbackSub;

  @override
  Future<void> signOut() => _datasource.clearDevSub();

  static Never _unsupported() => throw UnsupportedError(
    'AUTH_MODE=dev-bypass no tiene registro/login: usa Cognito.',
  );

  @override
  Future<void> signUp(String email, String password, String name) async =>
      _unsupported();

  @override
  Future<void> confirmSignUp(String email, String code) async => _unsupported();

  @override
  Future<void> resendSignUpCode(String email) async => _unsupported();

  @override
  Future<void> signIn(String email, String password) async => _unsupported();

  @override
  Future<void> completeNewPassword(String newPassword) async => _unsupported();
}
