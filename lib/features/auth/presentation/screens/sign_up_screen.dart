import 'package:flutter/material.dart';

import '../../../../core/auth/auth_repository.dart';
import '../../../../core/auth/cognito_auth_repository.dart'
    show meetsPasswordPolicy;
import '../widgets/auth_widgets.dart';

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({
    super.key,
    required this.authRepository,
    required this.onSignedUp,
    required this.onBack,
  });

  final AuthRepository authRepository;

  /// Recibe el correo registrado; la app pasa a la verificación.
  final ValueChanged<String> onSignedUp;
  final VoidCallback onBack;

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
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
      await widget.authRepository.signUp(
        email,
        _password.text,
        _name.text.trim(),
      );
      if (!mounted) return;
      widget.onSignedUp(email);
      return;
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Crea tu cuenta',
      subtitle: 'Te enviaremos un código para verificar tu correo.',
      onBack: _busy ? null : widget.onBack,
      children: [
        if (_error != null)
          AuthBanner(key: const Key('auth_error'), message: _error!),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('auth_name'),
                controller: _name,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                decoration: authInputDecoration('Nombre'),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Ingresa tu nombre.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                key: const Key('auth_email'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: authInputDecoration('Correo electrónico'),
                validator: validateEmail,
              ),
              const SizedBox(height: 16),
              PasswordField(
                key: const Key('auth_password'),
                controller: _password,
                label: 'Contraseña',
                onChanged: (_) => setState(() {}),
                validator: (v) => meetsPasswordPolicy(v ?? '')
                    ? null
                    : 'La contraseña no cumple los requisitos.',
              ),
              const SizedBox(height: 12),
              PasswordPolicyChecklist(password: _password.text),
              const SizedBox(height: 24),
              AuthSubmitButton(
                label: 'Crear cuenta',
                busy: _busy,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
