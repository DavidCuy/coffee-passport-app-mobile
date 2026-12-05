// Fakes compartidos de los tests de pantallas de auth (TASK-017).
// Sin mocktail (no está en pubspec): fakes a mano.
import 'dart:convert';

import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/core/auth/auth_session.dart';
import 'package:coffee_passport_app/core/network/api_client.dart';
import 'package:http/http.dart' as http;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

class FakeAuthRepository implements AuthRepository {
  final calls = <String>[];
  AuthException? signInError;
  AuthException? signUpError;
  AuthException? confirmError;
  AuthException? resendError;
  AuthException? newPasswordError;
  String? token = 'access-fake';

  @override
  Future<void> signUp(String email, String password, String name) async {
    calls.add('signUp:$email:$name');
    if (signUpError != null) throw signUpError!;
  }

  @override
  Future<void> confirmSignUp(String email, String code) async {
    calls.add('confirm:$email:$code');
    if (confirmError != null) throw confirmError!;
  }

  @override
  Future<void> resendSignUpCode(String email) async {
    calls.add('resend:$email');
    if (resendError != null) throw resendError!;
  }

  @override
  Future<void> signIn(String email, String password) async {
    calls.add('signIn:$email');
    if (signInError != null) throw signInError!;
  }

  @override
  Future<void> completeNewPassword(String newPassword) async {
    calls.add('completeNewPassword:$newPassword');
    if (newPasswordError != null) throw newPasswordError!;
  }

  @override
  Future<String?> currentAccessToken() async => token;

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    token = null;
  }
}

/// `AuthSession` con repo fake y backend HTTP simulado. [profileStatus]
/// es el código que devuelve `POST /auth/register-profile`.
class AuthHarness {
  AuthHarness({this.profileStatus = 201}) {
    final client = MockClient((request) async {
      requests.add(request);
      return http.Response(jsonEncode({'ok': true}), profileStatus,
          headers: {'content-type': 'application/json'});
    });
    session = AuthSession(
      authRepository: repo,
      apiClient: ApiClient(
        httpClient: client,
        authRepository: repo,
        authMode: 'cognito',
      ),
    );
  }

  final repo = FakeAuthRepository();
  final requests = <http.BaseRequest>[];
  int profileStatus;
  late final AuthSession session;

  Iterable<http.BaseRequest> get profileCalls =>
      requests.where((r) => r.url.path.endsWith('/auth/register-profile'));
}

/// `pumpAndSettle` no termina mientras el botón muestra su spinner
/// (animación infinita, p. ej. tras un login ok el estado sigue ocupado).
extension SettleX on WidgetTester {
  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await pump(const Duration(milliseconds: 50));
    }
  }
}

/// La fuente de test (Ahem) es ancha: la fila del requisito "símbolo" de
/// la política desborda 28 px a 420 px de ancho. Con fuente real cabe; en
/// los tests se reduce el texto (ver hallazgo en el reporte).
MaterialApp authApp({required Widget home}) => MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(0.7)),
        child: child!,
      ),
      home: home,
    );
