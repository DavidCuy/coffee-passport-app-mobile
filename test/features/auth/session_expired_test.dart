// SES-05, EXP-01..EXP-04 (TASK-017). (S9) El guardia central lo define
// mobile-flutter-dev: aquí se asume `CoffeePassportApp(authRepository: fake)`
// con `ApiClient` compartido que, ante `SessionExpiredException`, lleva a
// `LoginScreen`. Ajustar el disparador (`triggerSessionExpired`) al real.
import 'package:coffee_passport_app/features/auth/presentation/screens/login_screen.dart';
import 'package:coffee_passport_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_fakes.dart';

void main() {
  testWidgets('SES-05 sin token al arrancar -> LoginScreen', (t) async {
    final repo = FakeAuthRepository()..token = null;
    await t.pumpWidget(CoffeePassportApp(authRepository: repo));
    await t.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('EXP-01/03 sesión expirada -> login con aviso, sin volver atrás', (t) async {
    final repo = FakeAuthRepository();
    await t.pumpWidget(CoffeePassportApp(authRepository: repo));
    await t.pumpAndSettle();
    // TODO(S9): disparar SessionExpiredException como lo exponga el guardia.
    repo.token = null;
    await t.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.byKey(const Key('auth_session_expired_notice')), findsOneWidget);
    await t.pageBack();
    await t.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });
}
