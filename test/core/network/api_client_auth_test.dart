// NET-01..08 y ENV-04 (sin doble barra). Supuesto S3: ApiClient recibe
// `authRepository` y `authMode`; lanza SessionExpiredException tras 401 doble.
import 'dart:convert';

import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/core/network/api_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class FakeAuth implements AuthRepository {
  FakeAuth(this.tokens);
  final List<String?> tokens;
  int calls = 0;

  @override
  Future<String?> currentAccessToken() async =>
      tokens[calls < tokens.length ? calls++ : tokens.length - 1];

  @override
  noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

void main() {
  late List<http.Request> seen;

  MockClient client(List<int> statuses) {
    seen = [];
    var i = 0;
    return MockClient((req) async {
      seen.add(req);
      final s = statuses[i < statuses.length ? i++ : statuses.length - 1];
      return http.Response(jsonEncode({'message': 'm'}), s);
    });
  }

  ApiClient build(http.Client c, AuthRepository a, {String mode = 'cognito'}) =>
      ApiClient(httpClient: c, authRepository: a, authMode: mode);

  test('NET-01/02 cognito: Bearer access token y ningún X-Auth-*', () async {
    final api = build(client([200]), FakeAuth(['access-1']));
    await api.get('/passport');
    final h = seen.single.headers;
    expect(h['Authorization'], 'Bearer access-1');
    expect(h.keys.where((k) => k.toLowerCase().startsWith('x-auth')), isEmpty);
  });

  test('NET-03 dev-bypass: X-Auth-User-Sub y sin Authorization', () async {
    final api = build(client([200]), FakeAuth(['dev-sub']), mode: 'dev-bypass');
    await api.get('/passport');
    expect(seen.single.headers['X-Auth-User-Sub'], 'dev-sub');
    expect(seen.single.headers.containsKey('Authorization'), isFalse);
  });

  test('NET-04 Bearer en GET/POST/PATCH/DELETE', () async {
    final api = build(client([200]), FakeAuth(['t']));
    await api.get('/a');
    await api.post('/a', body: {'k': 1});
    await api.patch('/a', body: {'k': 1});
    await api.delete('/a');
    expect(seen.map((r) => r.method), ['GET', 'POST', 'PATCH', 'DELETE']);
    expect(seen.every((r) => r.headers['Authorization'] == 'Bearer t'), isTrue);
  });

  test('NET-05 401 -> refresh y un reintento con token nuevo', () async {
    final auth = FakeAuth(['old', 'new']);
    final api = build(client([401, 200]), auth);
    await api.get('/passport');
    expect(seen, hasLength(2));
    expect(seen[0].headers['Authorization'], 'Bearer old');
    expect(seen[1].headers['Authorization'], 'Bearer new');
  });

  test('NET-06 401 persistente: 2 requests y sesión expirada', () async {
    final api = build(client([401, 401]), FakeAuth(['a', 'b']));
    await expectLater(api.get('/passport'), throwsA(isA<SessionExpiredException>()));
    expect(seen, hasLength(2));
  });

  test('NET-07 403/404 no reintentan', () async {
    for (final s in [403, 404]) {
      final api = build(client([s]), FakeAuth(['t']));
      await expectLater(api.get('/x'), throwsA(isA<ApiException>()));
      expect(seen, hasLength(1));
    }
  });

  test('NET-08 sin token no pega al backend', () async {
    final api = build(client([200]), FakeAuth([null]));
    await expectLater(api.get('/x'), throwsA(isA<SessionExpiredException>()));
    expect(seen, isEmpty);
  });
}
