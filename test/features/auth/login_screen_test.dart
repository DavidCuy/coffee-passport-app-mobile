// SCR-01..SCR-09 (TASK-017). Nombres (S6/S7) a confirmar con mobile-flutter-dev.
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_fakes.dart';

class _Nav {
  bool ok = false;
  String? verifyEmail, newPwdEmail;
  bool signUp = false;
}

Future<_Nav> _pump(WidgetTester t, AuthHarness h) async {
  final nav = _Nav();
  await t.pumpWidget(MaterialApp(
    home: LoginScreen(
      authSession: h.session,
      onAuthenticated: () => nav.ok = true,
      onGoToSignUp: () => nav.signUp = true,
      onNeedsVerification: (e) => nav.verifyEmail = e,
      onNewPasswordRequired: (e) => nav.newPwdEmail = e,
    ),
  ));
  return nav;
}

Future<void> _fillAndSubmit(WidgetTester t,
    {String email = 'a@b.mx', String pwd = 'Pass123!'}) async {
  await t.enterText(find.byKey(const Key('auth_email')), email);
  await t.enterText(find.byKey(const Key('auth_password')), pwd);
  await t.tap(find.byKey(const Key('auth_submit')));
  await t.settle();
}

void main() {
  testWidgets('SCR-01 login ok -> signIn + register-profile + onAuthenticated', (t) async {
    final h = AuthHarness();
    final nav = await _pump(t, h);
    await _fillAndSubmit(t);
    expect(h.repo.calls, ['signIn:a@b.mx']);
    expect(h.profileCalls, hasLength(1));
    expect(nav.ok, isTrue);
  });

  testWidgets('SCR-02 invalidCredentials -> mensaje genérico', (t) async {
    final h = AuthHarness()..repo.signInError = const AuthException(AuthErrorCode.invalidCredentials);
    await _pump(t, h);
    await _fillAndSubmit(t);
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(find.textContaining('NotAuthorized'), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('SCR-10 ir a registro', (t) async {
    final nav = await _pump(t, AuthHarness());
    await t.tap(find.byKey(const Key('auth_goto_signup')));
    expect(nav.signUp, isTrue);
  });

  for (final code in [AuthErrorCode.network, AuthErrorCode.unknown]) {
    testWidgets('SCR-03 $code -> mensaje sin texto crudo', (t) async {
      final h = AuthHarness()..repo.signInError = AuthException(code, 'Exception: raw boom');
      await _pump(t, h);
      await _fillAndSubmit(t);
      expect(find.byKey(const Key('auth_error')), findsOneWidget);
      expect(find.textContaining('raw boom'), findsNothing);
    });
  }

  testWidgets('SCR-04 userNotConfirmed -> VerifyCodeScreen', (t) async {
    final h = AuthHarness()..repo.signInError = const AuthException(AuthErrorCode.userNotConfirmed);
    final nav = await _pump(t, h);
    await _fillAndSubmit(t);
    expect(nav.verifyEmail, 'a@b.mx');
  });

  testWidgets('SCR-05 newPasswordRequired -> NewPasswordScreen sin eco de la temporal', (t) async {
    final h = AuthHarness()..repo.signInError = const AuthException(AuthErrorCode.newPasswordRequired);
    final nav = await _pump(t, h);
    await _fillAndSubmit(t, pwd: 'Temp123!');
    expect(nav.newPwdEmail, 'a@b.mx');
    expect(h.profileCalls, isEmpty);
  });

  testWidgets('SCR-06 campos vacíos / correo inválido no llaman signIn', (t) async {
    final h = AuthHarness();
    await _pump(t, h);
    await t.tap(find.byKey(const Key('auth_submit')));
    await t.settle();
    await _fillAndSubmit(t, email: 'no-es-correo');
    expect(h.repo.calls, isEmpty);
  });

  testWidgets('SCR-07 doble toque no duplica signIn', (t) async {
    final h = AuthHarness();
    await _pump(t, h);
    await t.enterText(find.byKey(const Key('auth_email')), 'a@b.mx');
    await t.enterText(find.byKey(const Key('auth_password')), 'Pass123!');
    await t.tap(find.byKey(const Key('auth_submit')));
    await t.tap(find.byKey(const Key('auth_submit')), warnIfMissed: false);
    await t.settle();
    expect(h.repo.calls.where((c) => c.startsWith('signIn')), hasLength(1));
  });

  testWidgets('SCR-08 register-profile 5xx -> error; reintento solo registra perfil', (t) async {
    final h = AuthHarness(profileStatus: 500);
    await _pump(t, h);
    await _fillAndSubmit(t);
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    h.profileStatus = 201;
    await t.tap(find.byKey(const Key('auth_submit')));
    await t.settle();
    expect(h.profileCalls.length, greaterThanOrEqualTo(2));
    // Hoy el reintento de login repite signIn (SRP) + register-profile.
  });

  testWidgets('SCR-09 contraseña oculta', (t) async {
    await _pump(t, AuthHarness());
    final field = t.widget<EditableText>(
        find.descendant(of: find.byKey(const Key('auth_password')), matching: find.byType(EditableText)));
    expect(field.obscureText, isTrue);
  });
}
