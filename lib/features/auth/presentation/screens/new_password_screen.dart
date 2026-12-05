import 'package:flutter/material.dart';

import '../../../../core/auth/auth_session.dart';
import '../../../../core/auth/cognito_auth_repository.dart'
    show meetsPasswordPolicy;
import '../widgets/auth_widgets.dart';

/// "Crea tu contraseña nueva" (challenge `NEW_PASSWORD_REQUIRED`): el
/// primer login con contraseña temporal pasa por aquí y luego por
/// `register-profile` (vía [AuthSession.completeNewPassword]).
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({
    super.key,
    required this.authSession,
    required this.email,
    required this.onAuthenticated,
    required this.onBack,
    this.requiresName = false,
  });

  final AuthSession authSession;
  final String email;
  final VoidCallback onAuthenticated;

  /// Volver al login (p. ej. si el challenge ya no existe).
  final VoidCallback onBack;

  /// El pool exige `name` (usuario creado por admin sin él).
  final bool requiresName;

  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    _name.dispose();
    super.dispose();
  }

  bool get _valid =>
      meetsPasswordPolicy(_password.text) &&
      _password.text == _confirm.text &&
      (!widget.requiresName || _name.text.trim().isNotEmpty);

  Future<void> _submit() async {
    if (_busy || !_valid) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.authSession.completeNewPassword(
        widget.email,
        _password.text,
        name: widget.requiresName ? _name.text.trim() : null,
      );
      if (!mounted) return;
      widget.onAuthenticated();
      return;
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _error = authErrorMessage(e));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final mismatch =
        _confirm.text.isNotEmpty && _password.text != _confirm.text;
    return AuthScaffold(
      title: 'Crea tu contraseña nueva',
      subtitle:
          'Tu contraseña temporal ya cumplió su función. Elige una nueva '
          'para ${widget.email}.',
      onBack: _busy ? null : widget.onBack,
      children: [
        if (_error != null)
          AuthBanner(key: const Key('auth_error'), message: _error!),
        if (widget.requiresName) ...[
          TextFormField(
            key: const Key('auth_name'),
            controller: _name,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
            decoration: authInputDecoration('Nombre'),
          ),
          const SizedBox(height: 16),
        ],
        PasswordField(
          key: const Key('auth_new_password'),
          controller: _password,
          label: 'Contraseña nueva',
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.next,
        ),
        const SizedBox(height: 12),
        PasswordPolicyChecklist(password: _password.text),
        const SizedBox(height: 16),
        PasswordField(
          key: const Key('auth_new_password_confirm'),
          controller: _confirm,
          label: 'Confirma la contraseña',
          onChanged: (_) => setState(() {}),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        if (mismatch)
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'Las contraseñas no coinciden.',
              key: Key('auth_mismatch'),
              style: TextStyle(fontSize: 13),
            ),
          ),
        const SizedBox(height: 24),
        AuthSubmitButton(
          label: 'Guardar y entrar',
          busy: _busy,
          onPressed: _valid ? _submit : null,
        ),
      ],
    );
  }
}
