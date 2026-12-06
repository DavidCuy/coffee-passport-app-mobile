// VER-01..VER-07 (TASK-017). VER-06 (cooldown) solo si el diseño lo define.
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/verify_code_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_fakes.dart';

bool verified = false;

Future<void> _pump(WidgetTester t, AuthHarness h) {
  verified = false;
  return t.pumpWidget(MaterialApp(
    home: VerifyCodeScreen(
        authRepository: h.repo,
        email: 'a@b.mx',
        onVerified: () => verified = true,
        onBack: () {}),
  ));
}

Future<void> _code(WidgetTester t, String code) async {
  await t.enterText(find.byKey(const Key('auth_code')), code);
  await t.tap(find.byKey(const Key('auth_submit')));
  await t.settle();
}

void main() {
  setUp(tallViewSetUp);

  testWidgets('VER-01 código correcto -> confirmSignUp y vuelta a login', (t) async {
    final h = AuthHarness();
    await _pump(t, h);
    await _code(t, '123456');
    expect(h.repo.calls, ['confirm:a@b.mx:123456']);
    expect(verified, isTrue);
  });

  testWidgets('VER-02 codeMismatch -> error y reintento posible', (t) async {
    final h = AuthHarness()..repo.confirmError = const AuthException(AuthErrorCode.codeMismatch);
    await _pump(t, h);
    await _code(t, '000000');
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(find.byType(VerifyCodeScreen), findsOneWidget);
  });

  testWidgets('VER-03 expiredCode -> error y opción de reenviar', (t) async {
    final h = AuthHarness()..repo.confirmError = const AuthException(AuthErrorCode.expiredCode);
    await _pump(t, h);
    await _code(t, '123456');
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(find.byKey(const Key('auth_resend')), findsOneWidget);
  });

  testWidgets('VER-04 reenviar llama resendSignUpCode una vez', (t) async {
    final h = AuthHarness();
    await _pump(t, h);
    await t.tap(find.byKey(const Key('auth_resend')));
    await t.settle();
    expect(h.repo.calls, ['resend:a@b.mx']);
  });

  testWidgets('VER-05 limitExceeded al reenviar no crashea', (t) async {
    final h = AuthHarness()..repo.resendError = const AuthException(AuthErrorCode.limitExceeded);
    await _pump(t, h);
    await t.tap(find.byKey(const Key('auth_resend')));
    await t.settle();
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  for (final bad in ['', '12', 'abcdef']) {
    testWidgets('VER-07 código "$bad" no llama confirmSignUp', (t) async {
      final h = AuthHarness();
      await _pump(t, h);
      await _code(t, bad);
      expect(h.repo.calls, isEmpty);
    });
  }

  testWidgets('VER-07b más de 6 dígitos se rechaza (sin maxLength)', (t) async {
    final h = AuthHarness();
    await _pump(t, h);
    await _code(t, '1234567');
    expect(h.repo.calls, isEmpty);
  });
}
