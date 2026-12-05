// PROF-01..04. Supuesto: `AuthSession`/`signInAndRegister` (S6) hace
// signIn + POST /auth/register-profile. Ajustar el nombre al código real.
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/core/auth/auth_session.dart';
import 'package:coffee_passport_app/core/network/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _Auth implements AuthRepository {
  int signIns = 0;
  @override
  Future<void> signIn(String email, String password) async => signIns++;
  @override
  Future<String?> currentAccessToken() async => 'tok';
  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late List<http.Request> seen;
  late _Auth auth;

  AuthSession build(List<int> statuses) {
    seen = [];
    auth = _Auth();
    var i = 0;
    final api = ApiClient(
      httpClient: MockClient((r) async {
        seen.add(r);
        final s = statuses[i < statuses.length ? i++ : statuses.length - 1];
        return http.Response('{}', s);
      }),
      authRepository: auth,
      authMode: 'cognito',
    );
    return AuthSession(authRepository: auth, apiClient: api);
  }

  test('PROF-01 login llama register-profile con email y Bearer', () async {
    final s = build([201]);
    await s.signIn('a@b.mx', 'Pass123!');
    expect(seen.single.url.path, endsWith('/auth/register-profile'));
    expect(seen.single.body, contains('a@b.mx'));
    expect(seen.single.headers['Authorization'], 'Bearer tok');
  });

  test('PROF-02/03 201 y 200 son éxito; login repetido es idempotente', () async {
    final s = build([201, 200]);
    await s.signIn('a@b.mx', 'Pass123!');
    await s.signIn('a@b.mx', 'Pass123!');
    expect(seen, hasLength(2));
  });

  test('PROF-04 5xx en register-profile propaga error, sesión sigue iniciada', () async {
    final s = build([500]);
    await expectLater(s.signIn('a@b.mx', 'Pass123!'), throwsA(isA<ApiException>()));
    expect(auth.signIns, 1);
  });
}
