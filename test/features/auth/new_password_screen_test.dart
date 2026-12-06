// PWD-01..PWD-06 (TASK-017): validación en vivo de la política.
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/new_password_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_fakes.dart';

Future<void> _pump(WidgetTester t, AuthHarness h, {VoidCallback? onOk}) =>
    t.pumpWidget(
      authApp(
        home: NewPasswordScreen(
          authSession: h.session,
          email: 'a@b.mx',
          onAuthenticated: onOk ?? () {},
          onBack: () {},
        ),
      ),
    );

/// Requisito cumplido <=> su fila muestra el icono de check.
bool _met(WidgetTester t, String id) => t.any(
  find.descendant(
    of: find.byKey(Key('auth_policy_$id')),
    matching: find.byIcon(Icons.check_circle),
  ),
);

Future<void> _type(WidgetTester t, String pwd, {String? confirm}) async {
  await t.enterText(find.byKey(const Key('auth_new_password')), pwd);
  await t.enterText(
    find.byKey(const Key('auth_new_password_confirm')),
    confirm ?? pwd,
  );
  await t.pump();
}

void main() {
  setUp(tallViewSetUp);

  testWidgets('PWD-01 cada requisito se marca en vivo', (t) async {
    final h = AuthHarness();
    await _pump(t, h);
    final field = find.byKey(const Key('auth_new_password'));

    await t.enterText(field, 'abc');
    await t.pump();
    expect(_met(t, 'lower'), isTrue);
    expect(_met(t, 'upper'), isFalse);
    expect(_met(t, 'length'), isFalse);

    await t.enterText(field, 'abcdefgH');
    await t.pump();
    expect(_met(t, 'upper'), isTrue);
    expect(_met(t, 'length'), isTrue);
    expect(_met(t, 'number'), isFalse);
    expect(_met(t, 'symbol'), isFalse);

    await t.enterText(field, 'abcdefgH1!');
    await t.pump();
    for (final id in ['length', 'upper', 'lower', 'number', 'symbol']) {
      expect(_met(t, id), isTrue, reason: id);
    }
  });

  for (final bad in [
    'Ab1!',
    'sinmayuscula1!',
    'SINMINUSCULA1!',
    'SinNumero!!',
    'SinSimbolo12',
  ]) {
    testWidgets('PWD-02 "$bad" no envía', (t) async {
      final h = AuthHarness();
      await _pump(t, h);
      await _type(t, bad);
      await t.tap(find.byKey(const Key('auth_submit')), warnIfMissed: false);
      await t.settle();
      expect(h.repo.calls, isEmpty);
    });
  }

  testWidgets(
    'PWD-03 válida -> completeNewPassword + register-profile + onAuthenticated',
    (t) async {
      final h = AuthHarness();
      var ok = false;
      await _pump(t, h, onOk: () => ok = true);
      await _type(t, 'Nueva123!');
      await t.tap(find.byKey(const Key('auth_submit')));
      await t.settle();
      expect(h.repo.calls, ['completeNewPassword:Nueva123!']);
      expect(h.profileCalls, hasLength(1));
      expect(ok, isTrue);
    },
  );

  testWidgets('PWD-04 confirmación distinta -> aviso y envío deshabilitado', (
    t,
  ) async {
    final h = AuthHarness();
    await _pump(t, h);
    await _type(t, 'Nueva123!', confirm: 'Otra1234!');
    expect(find.byKey(const Key('auth_mismatch')), findsOneWidget);
    await t.tap(find.byKey(const Key('auth_submit')), warnIfMissed: false);
    await t.settle();
    expect(h.repo.calls, isEmpty);
  });

  testWidgets('PWD-05 invalidPassword del pool -> error y permanece', (
    t,
  ) async {
    final h = AuthHarness()
      ..repo.newPasswordError = const AuthException(
        AuthErrorCode.invalidPassword,
      );
    await _pump(t, h);
    await _type(t, 'Nueva123!');
    await t.tap(find.byKey(const Key('auth_submit')));
    await t.settle();
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(find.byType(NewPasswordScreen), findsOneWidget);
  });

  testWidgets('PWD-06 error de red -> mensaje, sin crash', (t) async {
    final h = AuthHarness()
      ..repo.newPasswordError = const AuthException(AuthErrorCode.network);
    await _pump(t, h);
    await _type(t, 'Nueva123!');
    await t.tap(find.byKey(const Key('auth_submit')));
    await t.settle();
    expect(find.byKey(const Key('auth_error')), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('requiresName: pide nombre, bloquea sin él y lo envía', (
    t,
  ) async {
    final h = AuthHarness();
    await t.pumpWidget(
      authApp(
        home: NewPasswordScreen(
          authSession: h.session,
          email: 'a@b.mx',
          requiresName: true,
          onAuthenticated: () {},
          onBack: () {},
        ),
      ),
    );
    expect(find.byKey(const Key('auth_name')), findsOneWidget);
    await _type(t, 'Nueva123!');
    await t.tap(find.byKey(const Key('auth_submit')), warnIfMissed: false);
    await t.settle();
    expect(h.repo.calls, isEmpty);
    await t.enterText(find.byKey(const Key('auth_name')), 'David Cuy');
    await t.pump();
    await t.tap(find.byKey(const Key('auth_submit')));
    await t.settle();
    expect(h.repo.calls, ['completeNewPassword:Nueva123!:David Cuy']);
  });

  testWidgets('sin requiresName no muestra el campo de nombre', (t) async {
    await _pump(t, AuthHarness());
    expect(find.byKey(const Key('auth_name')), findsNothing);
  });

  testWidgets('320 px con textScaler 2.0: sin overflow en la política', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final h = AuthHarness();
    await t.pumpWidget(
      MaterialApp(
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(
            c,
          ).copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: NewPasswordScreen(
          authSession: h.session,
          email: 'a@b.mx',
          requiresName: true,
          onAuthenticated: () {},
          onBack: () {},
        ),
      ),
    );
    await t.pump();
    expect(t.takeException(), isNull);
  });
}
