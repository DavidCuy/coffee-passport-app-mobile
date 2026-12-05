import 'package:flutter/material.dart';

import '../../../core/auth/auth_repository.dart';
import '../../../core/auth/auth_session.dart';
import '../../../core/auth/cognito_auth_repository.dart'
    show NewPasswordChallengeInfo;
import '../../../core/network/api_client.dart';
import 'screens/login_screen.dart';
import 'screens/new_password_screen.dart';
import 'screens/sign_up_screen.dart';
import 'screens/verify_code_screen.dart';

enum _Step { login, signUp, verify, newPassword }

/// Flujo de acceso sin sesión: login, registro, verificación y contraseña
/// nueva. Es un único widget con estado (no usa rutas): al iniciar sesión
/// la app lo reemplaza por las pestañas y no queda nada atrás en el stack.
class AuthFlow extends StatefulWidget {
  const AuthFlow({
    super.key,
    required this.authRepository,
    required this.onAuthenticated,
    this.notice,
    this.noticeKey = const Key('auth_notice'),
  });

  final AuthRepository authRepository;
  final VoidCallback onAuthenticated;

  /// Aviso inicial en el login (p. ej. "Tu sesión expiró").
  final String? notice;
  final Key noticeKey;

  @override
  State<AuthFlow> createState() => _AuthFlowState();
}

class _AuthFlowState extends State<AuthFlow> {
  late final ApiClient _apiClient = ApiClient(
    authRepository: widget.authRepository,
  );
  late final AuthSession _session = AuthSession(
    authRepository: widget.authRepository,
    apiClient: _apiClient,
  );

  _Step _step = _Step.login;
  String _email = '';
  String? _notice;
  bool _requiresName = false;
  late Key _noticeKey = widget.noticeKey;

  @override
  void initState() {
    super.initState();
    _notice = widget.notice;
  }

  @override
  void dispose() {
    _apiClient.close();
    super.dispose();
  }

  void _go(_Step step, {String? email, String? notice}) => setState(() {
    _step = step;
    _noticeKey = const Key('auth_notice');
    if (email != null) _email = email;
    _notice = notice;
  });

  /// Entra a la verificación; si el usuario llegó desde un login sin
  /// confirmar, manda un código nuevo (quizá nunca recibió el primero).
  void _goVerify(String email, {bool resend = false}) {
    _go(_Step.verify, email: email);
    if (resend) {
      widget.authRepository.resendSignUpCode(email).catchError((_) {});
    }
  }

  @override
  Widget build(BuildContext context) {
    // Atrás en Android desde registro/verificación/contraseña nueva vuelve
    // al login en vez de cerrar la app.
    return PopScope(
      canPop: _step == _Step.login,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _go(_Step.login);
      },
      child: _buildStep(),
    );
  }

  Widget _buildStep() {
    switch (_step) {
      case _Step.signUp:
        return SignUpScreen(
          authRepository: widget.authRepository,
          onSignedUp: _goVerify,
          onBack: () => _go(_Step.login),
        );
      case _Step.verify:
        return VerifyCodeScreen(
          authRepository: widget.authRepository,
          email: _email,
          onVerified: () => _go(
            _Step.login,
            notice: 'Tu cuenta quedó verificada. Inicia sesión.',
          ),
          onBack: () => _go(_Step.login),
        );
      case _Step.newPassword:
        return NewPasswordScreen(
          authSession: _session,
          email: _email,
          requiresName: _requiresName,
          onAuthenticated: widget.onAuthenticated,
          onBack: () => _go(_Step.login),
        );
      case _Step.login:
        return LoginScreen(
          authSession: _session,
          initialEmail: _email,
          notice: _notice,
          noticeKey: _noticeKey,
          onAuthenticated: widget.onAuthenticated,
          onGoToSignUp: () => _go(_Step.signUp),
          onNeedsVerification: (email) => _goVerify(email, resend: true),
          onNewPasswordRequired: (email) {
            final auth = widget.authRepository;
            _requiresName =
                auth is NewPasswordChallengeInfo &&
                (auth as NewPasswordChallengeInfo).newPasswordRequiresName;
            _go(_Step.newPassword, email: email);
          },
        );
    }
  }
}
