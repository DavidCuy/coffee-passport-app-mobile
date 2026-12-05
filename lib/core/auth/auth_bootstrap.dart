import '../config/env.dart';
import 'auth_repository.dart';
import 'cognito_auth_repository.dart';
import 'dev_bypass_auth_repository.dart';

/// Instancia el [AuthRepository] según `Env.authMode`.
AuthRepository createAuthRepository() => Env.authMode == Env.modeDevBypass
    ? DevBypassAuthRepository()
    : CognitoAuthRepository();
