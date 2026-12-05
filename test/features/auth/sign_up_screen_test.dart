// REG-01..REG-05 (TASK-017).
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/verify_code_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_fakes.dart';

Future<void> _submit(WidgetTester t, AuthHarness h,
    {String name = '  Ana  ', String pwd = 'Pass123!'}) async {
  await t.pumpWidget(MaterialApp(home: SignUpScreen(authSession: h.session)));
  await t.enterText(find.byKey(const Key('auth_name')), name);
  await t.enterText(find.byKey(const Key('auth_email')), 'a@b.mx');
  await t.enterText(find.byKey(const Key('auth_password')), pwd);
  await t.tap(find.byKey(const Key('auth_submit')));
  await t.pumpAndSettle();
}

void main() {
  testWidgets('REG-01 signUp con name recortado -> verificación', (t) async {
    final h = AuthHarness();
    await _submit(t, h);
    expect(h.repo.calls, ['signUp:a@b.mx:Ana']);
    expect(find.byType(VerifyCodeScreen), findsOneWidget);
  });

  testWidgets('REG-02 name vacío no llama signUp', (t) async {
    final h = AuthHarness();
    await _submit(t, h, name: '   ');
    expect(h.repo.calls, isEmpty);
  });

  testWidgets('REG-03 contraseña débil no llama signUp', (t) async {
    final h = AuthHarness();
    await _submit(t, h, pwd: 'abc');
    expect(h.repo.calls, isEmpty);
  });

  testWidgets('REG-04 invalidPassword del pool -> se queda en registro', (t) async {
    final h = AuthHarness()..repo.signUpError = const AuthException(AuthErrorCode.invalidPassword);
    await _submit(t, h);
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(find.byType(VerifyCodeScreen), findsNothing);
  });

  testWidgets('REG-05 correo ya registrado se comporta como éxito', (t) async {
    final h = AuthHarness(); // el repo no lanza (contrato de AuthRepository.signUp)
    await _submit(t, h);
    expect(find.byType(VerifyCodeScreen), findsOneWidget);
  });
}
