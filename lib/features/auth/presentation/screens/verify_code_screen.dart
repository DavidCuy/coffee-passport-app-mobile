import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/auth/auth_repository.dart';
import '../widgets/auth_widgets.dart';

class VerifyCodeScreen extends StatefulWidget {
  const VerifyCodeScreen({
    super.key,
    required this.authRepository,
    required this.email,
    required this.onVerified,
    required this.onBack,
  });

  final AuthRepository authRepository;
  final String email;
  final VoidCallback onVerified;
  final VoidCallback onBack;

  @override
  State<VerifyCodeScreen> createState() => _VerifyCodeScreenState();
}

class _VerifyCodeScreenState extends State<VerifyCodeScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  bool _busy = false;
  bool _resending = false;
  String? _error;
  String? _info;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await widget.authRepository.confirmSignUp(widget.email, _code.text);
      if (!mounted) return;
      widget.onVerified();
      return;
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _resend() async {
    if (_resending) return;
    setState(() {
      _resending = true;
      _error = null;
      _info = null;
    });
    try {
      await widget.authRepository.resendSignUpCode(widget.email);
      if (!mounted) return;
      // Mensaje neutro: no confirma que el correo exista.
      setState(
        () => _info =
            'Si el correo está registrado, te enviamos un código nuevo.',
      );
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(e));
    }
    if (mounted) setState(() => _resending = false);
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      title: 'Verifica tu correo',
      subtitle:
          'Escribe el código de 6 dígitos que enviamos a ${widget.email}.',
      onBack: _busy ? null : widget.onBack,
      children: [
        if (_info != null)
          AuthBanner(
            key: const Key('auth_notice'),
            message: _info!,
            isError: false,
          ),
        if (_error != null)
          AuthBanner(key: const Key('auth_error'), message: _error!),
        Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                key: const Key('auth_code'),
                controller: _code,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                maxLength: 6,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => _submit(),
                decoration: authInputDecoration('Código de verificación'),
                validator: (v) => RegExp(r'^\d{6}$').hasMatch(v?.trim() ?? '')
                    ? null
                    : 'Ingresa el código de 6 dígitos.',
              ),
              const SizedBox(height: 8),
              AuthSubmitButton(
                label: 'Verificar',
                busy: _busy,
                onPressed: _submit,
              ),
              const SizedBox(height: 8),
              TextButton(
                key: const Key('auth_resend'),
                onPressed: (_busy || _resending) ? null : _resend,
                child: const Text('Reenviar código'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
