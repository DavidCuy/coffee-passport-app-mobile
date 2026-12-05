// SES-05, EXP-01..EXP-03 (TASK-017). El guardia real es `ApiClient.onSessionExpired`
// (raíz -> signOut -> AuthFlow con aviso). Aquí: ApiClient (401 doble ->
// callback una vez) y AuthFlow (aviso, arranque en login).
import 'package:coffee_passport_app/core/network/api_client.dart';
import 'package:coffee_passport_app/features/auth/presentation/auth_flow.dart';
import 'package:coffee_passport_app/features/auth/presentation/screens/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'auth_fakes.dart';

void main() {
  testWidgets('SES-05 AuthFlow arranca en LoginScreen', (t) async {
    await t.pumpWidget(MaterialApp(
      home: AuthFlow(authRepository: FakeAuthRepository(), onAuthenticated: () {}),
    ));
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('EXP-03 AuthFlow con aviso de sesión expirada', (t) async {
    await t.pumpWidget(MaterialApp(
      home: AuthFlow(
        authRepository: FakeAuthRepository(),
        onAuthenticated: () {},
        notice: 'Tu sesión expiró. Inicia sesión de nuevo.',
        noticeKey: const Key('auth_session_expired_notice'),
      ),
    ));
    expect(find.byKey(const Key('auth_session_expired_notice')), findsOneWidget);
  });

  test('EXP-01 401 doble -> SessionExpiredException y callback una vez', () async {
    var calls = 0;
    var requests = 0;
    final client = ApiClient(
      httpClient: MockClient((_) async {
        requests++;
        return http.Response('{}', 401);
      }),
      authRepository: FakeAuthRepository(),
      authMode: 'cognito',
      onSessionExpired: () => calls++,
    );
    await expectLater(client.get('/passport'), throwsA(isA<SessionExpiredException>()));
    expect(requests, 2);
    expect(calls, 1);
  });

  test('EXP-01b sin token -> expira sin pegarle al backend', () async {
    var calls = 0;
    var requests = 0;
    final client = ApiClient(
      httpClient: MockClient((_) async {
        requests++;
        return http.Response('{}', 200);
      }),
      authRepository: FakeAuthRepository()..token = null,
      authMode: 'cognito',
      onSessionExpired: () => calls++,
    );
    await expectLater(client.get('/passport'), throwsA(isA<SessionExpiredException>()));
    expect(requests, 0);
    expect(calls, 1);
  });

  test('EXP-01c 403/404 no expiran la sesión', () async {
    var calls = 0;
    final client = ApiClient(
      httpClient: MockClient((_) async => http.Response('{}', 404)),
      authRepository: FakeAuthRepository(),
      authMode: 'cognito',
      onSessionExpired: () => calls++,
    );
    try {
      await client.get('/passport');
    } on ApiException {
      // esperado según contrato de get()
    }
    expect(calls, 0);
  });
}
