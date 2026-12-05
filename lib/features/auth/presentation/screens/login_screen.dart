import 'package:flutter/material.dart';

import '../../../../core/auth/auth_repository.dart';
import '../../../../core/auth/auth_session.dart';
import '../widgets/auth_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.authSession,
    required this.onAuthenticated,
    required this.onGoToSignUp,
    required this.onNeedsVerification,
    required this.onNewPasswordRequired,
    this.initialEmail,
    this.notice,
    this.noticeKey = const Key('auth_notice'),
  });

  final AuthSession authSession;
  final VoidCallback onAuthenticated;
  final VoidCallback onGoToSignUp;
  final ValueChanged<String> onNeedsVerification;
  final ValueChanged<String> onNewPasswordRequired;
  final String? initialEmail;

  /// Aviso informativo (cuenta verificada, sesión expirada).
  final String? notice;
  final Key noticeKey;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail);
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final email = _email.text.trim();
    try {
      await widget.authSession.signIn(email, _password.text);
      if (!mounted) return;
      widget.onAuthenticated();
      return;
    } on AuthException catch (e) {
      if (!mounted) return;
      if (e.code == AuthErrorCode.newPasswordRequired) {
        widget.onNewPasswordRequired(email);
        return;
      }
      if (e.code == AuthErrorCode.userNotConfirmed) {
        widget.onNeedsVerification(email);
        return;
      }
      setState(() => _error = authErrorMessage(e));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Inicia sesión',
      subtitle: 'Tu pasaporte de cafeterías te espera.',
      children: [
        if (widget.notice != null)
          AuthBanner(
            key: widget.noticeKey,
            message: widget.notice!,
            isError: false,
          ),
        if (_error != null)
          AuthBanner(key: const Key('auth_error'), message: _error!),
        Form(
          key: _formKey,
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  key: const Key('auth_email'),
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username],
                  textInputAction: TextInputAction.next,
                  decoration: authInputDecoration('Correo electrónico'),
                  validator: validateEmail,
                ),
                const SizedBox(height: 16),
                PasswordField(
                  key: const Key('auth_password'),
                  controller: _password,
                  label: 'Contraseña',
                  autofillHints: const [AutofillHints.password],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  validator: (v) => (v == null || v.isEmpty)
                      ? 'Ingresa tu contraseña.'
                      : null,
                ),
                const SizedBox(height: 24),
                AuthSubmitButton(
                  label: 'Entrar',
                  busy: _busy,
                  onPressed: _submit,
                ),
                const SizedBox(height: 8),
                TextButton(
                  key: const Key('auth_goto_signup'),
                  onPressed: _busy ? null : widget.onGoToSignUp,
                  child: const Text('Crear cuenta'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
