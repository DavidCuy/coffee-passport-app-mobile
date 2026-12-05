import 'package:flutter/material.dart';

import '../../../../core/auth/auth_repository.dart';
import '../../../../core/network/api_client.dart';
import '../../../passport/presentation/widgets/stamp_tile.dart'
    show PassportColors;

/// Copy es-MX por causa de fallo. Ningún mensaje revela si un correo
/// existe: credenciales malas y usuario inexistente se ven igual.
String authErrorMessage(Object error) {
  if (error is AuthException) {
    switch (error.code) {
      case AuthErrorCode.userNotConfirmed:
        return 'Tu cuenta aún no está verificada.';
      case AuthErrorCode.codeMismatch:
        return 'El código no es correcto. Revísalo e inténtalo de nuevo.';
      case AuthErrorCode.expiredCode:
        return 'El código venció. Solicita uno nuevo.';
      case AuthErrorCode.limitExceeded:
        return 'Demasiados intentos. Espera unos minutos e inténtalo de '
            'nuevo.';
      case AuthErrorCode.invalidCredentials:
        return 'Correo o contraseña incorrectos.';
      case AuthErrorCode.invalidPassword:
        return 'La contraseña no cumple los requisitos.';
      case AuthErrorCode.newPasswordRequired:
        return 'Debes crear una contraseña nueva para continuar.';
      case AuthErrorCode.network:
        return 'Sin conexión. Revisa tu internet e inténtalo de nuevo.';
      case AuthErrorCode.unknown:
        return 'Algo salió mal. Inténtalo de nuevo.';
    }
  }
  if (error is ApiException) {
    return 'Iniciaste sesión, pero no pudimos terminar de preparar tu '
        'perfil. Inténtalo de nuevo.';
  }
  return 'Algo salió mal. Inténtalo de nuevo.';
}

final _emailPattern = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

String? validateEmail(String? value) {
  final v = value?.trim() ?? '';
  if (v.isEmpty) return 'Ingresa tu correo.';
  if (!_emailPattern.hasMatch(v)) return 'Ingresa un correo válido.';
  return null;
}

/// Contenedor común: fondo plano, columna de ancho acotado, título
/// editorial. Sin gradientes ni sombras.
class AuthScaffold extends StatelessWidget {
  const AuthScaffold({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final List<Widget> children;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: PassportColors.background,
      appBar: onBack == null
          ? null
          : AppBar(
              backgroundColor: PassportColors.background,
              elevation: 0,
              scrolledUnderElevation: 0,
              leading: IconButton(
                key: const Key('auth_back'),
                icon: const Icon(Icons.arrow_back),
                onPressed: onBack,
              ),
            ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'PASAPORTE CAFÉ',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.6,
                      color: PassportColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: PassportColors.textPrimary,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      subtitle!,
                      style: const TextStyle(
                        color: PassportColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Banner plano de aviso (`isError == false`) o error.
class AuthBanner extends StatelessWidget {
  const AuthBanner({super.key, required this.message, this.isError = true});

  final String message;
  final bool isError;

  @override
  Widget build(BuildContext context) {
    final color = isError ? PassportColors.primary : PassportColors.textPrimary;
    return Container(
      padding: const EdgeInsets.all(12),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: PassportColors.surface2,
        border: Border(left: BorderSide(color: color, width: 3)),
      ),
      child: Text(message, style: TextStyle(color: color, height: 1.35)),
    );
  }
}

InputDecoration authInputDecoration(String label, {Widget? suffixIcon}) =>
    InputDecoration(
      labelText: label,
      filled: true,
      fillColor: PassportColors.surface,
      suffixIcon: suffixIcon,
      border: const OutlineInputBorder(borderRadius: BorderRadius.zero),
      enabledBorder: const OutlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: PassportColors.border),
      ),
    );

/// Campo de contraseña con botón mostrar/ocultar (oculta por defecto).
class PasswordField extends StatefulWidget {
  const PasswordField({
    super.key,
    required this.controller,
    required this.label,
    this.onChanged,
    this.validator,
    this.autofillHints,
    this.textInputAction,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String label;
  final ValueChanged<String>? onChanged;
  final FormFieldValidator<String>? validator;
  final Iterable<String>? autofillHints;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: widget.controller,
      obscureText: _obscure,
      enableSuggestions: false,
      autocorrect: false,
      onChanged: widget.onChanged,
      validator: widget.validator,
      autofillHints: widget.autofillHints,
      textInputAction: widget.textInputAction,
      onFieldSubmitted: widget.onSubmitted,
      decoration: authInputDecoration(
        widget.label,
        suffixIcon: IconButton(
          tooltip: _obscure ? 'Mostrar contraseña' : 'Ocultar contraseña',
          icon: Icon(
            _obscure
                ? Icons.visibility_outlined
                : Icons.visibility_off_outlined,
          ),
          onPressed: () => setState(() => _obscure = !_obscure),
        ),
      ),
    );
  }
}

/// Requisitos de la política del pool, con estado en vivo.
class PasswordPolicyChecklist extends StatelessWidget {
  const PasswordPolicyChecklist({super.key, required this.password});

  final String password;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Rule(
          key: const Key('auth_policy_length'),
          label: 'Al menos 8 caracteres',
          met: password.length >= 8,
        ),
        _Rule(
          key: const Key('auth_policy_upper'),
          label: 'Una mayúscula',
          met: RegExp(r'[A-Z]').hasMatch(password),
        ),
        _Rule(
          key: const Key('auth_policy_lower'),
          label: 'Una minúscula',
          met: RegExp(r'[a-z]').hasMatch(password),
        ),
        _Rule(
          key: const Key('auth_policy_number'),
          label: 'Un número',
          met: RegExp(r'[0-9]').hasMatch(password),
        ),
        _Rule(
          key: const Key('auth_policy_symbol'),
          label: 'Un símbolo (por ejemplo ! # \$ %)',
          met: RegExp(r'[^A-Za-z0-9\s]').hasMatch(password),
        ),
      ],
    );
  }
}

class _Rule extends StatelessWidget {
  const _Rule({super.key, required this.label, required this.met});

  final String label;
  final bool met;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$label, ${met ? 'cumplido' : 'pendiente'}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(
              met ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 16,
              color: met ? PassportColors.primary : PassportColors.textFaint,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  color: met
                      ? PassportColors.textPrimary
                      : PassportColors.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Botón primario con indicador mientras hay una petición en curso.
class AuthSubmitButton extends StatelessWidget {
  const AuthSubmitButton({
    super.key,
    required this.label,
    required this.busy,
    required this.onPressed,
  });

  final String label;
  final bool busy;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      key: const Key('auth_submit'),
      style: FilledButton.styleFrom(
        backgroundColor: PassportColors.primary,
        shape: const RoundedRectangleBorder(),
        padding: const EdgeInsets.symmetric(vertical: 16),
      ),
      onPressed: busy ? null : onPressed,
      child: busy
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Text(label),
    );
  }
}
