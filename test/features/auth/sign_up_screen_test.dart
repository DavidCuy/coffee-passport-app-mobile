// REG-01..REG-05 (TASK-017).
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/sign_up_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_fakes.dart';

Future<String?> _submit(WidgetTester t, AuthHarness h,
    {String name = '  Ana  ', String pwd = 'Pass123!'}) async {
  String? signedUp;
  await t.pumpWidget(authApp(
    home: SignUpScreen(
        authRepository: h.repo, onSignedUp: (e) => signedUp = e, onBack: () {}),
  ));
  await t.enterText(find.byKey(const Key('auth_name')), name);
  await t.enterText(find.byKey(const Key('auth_email')), 'a@b.mx');
  await t.enterText(find.byKey(const Key('auth_password')), pwd);
  await t.tap(find.byKey(const Key('auth_submit')));
  await t.settle();
  return signedUp;
}

void main() {
  setUp(tallViewSetUp);

  testWidgets('REG-01 signUp con name recortado -> verificación', (t) async {
    final h = AuthHarness();
    final e = await _submit(t, h);
    expect(h.repo.calls, ['signUp:a@b.mx:Ana']);
    expect(e, 'a@b.mx');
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
    final e = await _submit(t, h);
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(e, isNull);
  });

  testWidgets('REG-05 correo ya registrado se comporta como éxito', (t) async {
    final h = AuthHarness(); // el repo no lanza (contrato de AuthRepository.signUp)
    expect(await _submit(t, h), 'a@b.mx');
  });
}
