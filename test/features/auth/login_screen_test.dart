// SCR-01..SCR-09 (TASK-017). Nombres (S6/S7) a confirmar con mobile-flutter-dev.
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/login_screen.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/new_password_screen.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/verify_code_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_fakes.dart';

Future<void> _pump(WidgetTester t, AuthHarness h, {VoidCallback? onOk}) =>
    t.pumpWidget(MaterialApp(
      home: LoginScreen(authSession: h.session, onAuthenticated: onOk ?? () {}),
    ));

Future<void> _fillAndSubmit(WidgetTester t,
    {String email = 'a@b.mx', String pwd = 'Pass123!'}) async {
  await t.enterText(find.byKey(const Key('auth_email')), email);
  await t.enterText(find.byKey(const Key('auth_password')), pwd);
  await t.tap(find.byKey(const Key('auth_submit')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('SCR-01 login ok -> signIn + register-profile + onAuthenticated', (t) async {
    final h = AuthHarness();
    var ok = false;
    await _pump(t, h, onOk: () => ok = true);
    await _fillAndSubmit(t);
    expect(h.repo.calls, ['signIn:a@b.mx']);
    expect(h.profileCalls, hasLength(1));
    expect(ok, isTrue);
  });

  testWidgets('SCR-02 invalidCredentials -> mensaje genérico', (t) async {
    final h = AuthHarness()..repo.signInError = const AuthException(AuthErrorCode.invalidCredentials);
    await _pump(t, h);
    await _fillAndSubmit(t);
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(find.textContaining('NotAuthorized'), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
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
    await _pump(t, h);
    await _fillAndSubmit(t);
    expect(find.byType(VerifyCodeScreen), findsOneWidget);
    expect(find.text('a@b.mx'), findsWidgets);
  });

  testWidgets('SCR-05 newPasswordRequired -> NewPasswordScreen sin eco de la temporal', (t) async {
    final h = AuthHarness()..repo.signInError = const AuthException(AuthErrorCode.newPasswordRequired);
    await _pump(t, h);
    await _fillAndSubmit(t, pwd: 'Temp123!');
    expect(find.byType(NewPasswordScreen), findsOneWidget);
    expect(find.text('Temp123!'), findsNothing);
    expect(h.profileCalls, isEmpty);
  });

  testWidgets('SCR-06 campos vacíos / correo inválido no llaman signIn', (t) async {
    final h = AuthHarness();
    await _pump(t, h);
    await t.tap(find.byKey(const Key('auth_submit')));
    await t.pumpAndSettle();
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
    await t.pumpAndSettle();
    expect(h.repo.calls.where((c) => c.startsWith('signIn')), hasLength(1));
  });

  testWidgets('SCR-08 register-profile 5xx -> error; reintento solo registra perfil', (t) async {
    final h = AuthHarness(profileStatus: 500);
    await _pump(t, h);
    await _fillAndSubmit(t);
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    h.profileStatus = 201;
    await t.tap(find.byKey(const Key('auth_submit')));
    await t.pumpAndSettle();
    expect(h.profileCalls.length, greaterThanOrEqualTo(2));
    expect(h.repo.calls.where((c) => c.startsWith('signIn')).length, lessThanOrEqualTo(1));
  });

  testWidgets('SCR-09 contraseña oculta', (t) async {
    await _pump(t, AuthHarness());
    final field = t.widget<TextField>(
        find.descendant(of: find.byKey(const Key('auth_password')), matching: find.byType(TextField)).first);
    expect(field.obscureText, isTrue);
  });
}
