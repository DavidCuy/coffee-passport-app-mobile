// SES-01..SES-04 (TASK-017). Ver test/e2e/test-matrices/auth-cognito.md.
// (S8) `AuthSession.completeNewPassword(email, pwd)` y `AuthSession.signOut()`
// los añade mobile-flutter-dev en TASK-017.
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/core/network/api_client.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../features/auth/auth_fakes.dart';

void main() {
  test('SES-01 signIn registra el perfil una vez', () async {
    final h = AuthHarness();
    await h.session.signIn('a@b.mx', 'Pass123!');
    expect(h.profileCalls, hasLength(1));
  });

  test('SES-02 completeNewPassword llama register-profile con Bearer', () async {
    final h = AuthHarness();
    await h.session.completeNewPassword('a@b.mx', 'Nueva123!');
    expect(h.repo.calls, contains('completeNewPassword:Nueva123!'));
    expect(h.profileCalls, hasLength(1));
    expect(h.profileCalls.single.headers['Authorization'], 'Bearer access-fake');
  });

  test('SES-03 register-profile 5xx tras completar: error y sesión intacta', () async {
    final h = AuthHarness(profileStatus: 500);
    await expectLater(
      h.session.completeNewPassword('a@b.mx', 'Nueva123!'),
      throwsA(isA<ApiException>()),
    );
    expect(h.repo.token, isNotNull);
    expect(h.repo.calls, isNot(contains('signOut')));
  });

  test('SES-03b invalidPassword del pool no llama register-profile', () async {
    final h = AuthHarness();
    h.repo.newPasswordError = const AuthException(AuthErrorCode.invalidPassword);
    await expectLater(
      h.session.completeNewPassword('a@b.mx', 'x'),
      throwsA(isA<AuthException>()),
    );
    expect(h.profileCalls, isEmpty);
  });

  test('SES-04 signOut delega y deja sin token', () async {
    final h = AuthHarness();
    await h.session.signOut();
    expect(h.repo.calls, contains('signOut'));
    expect(await h.repo.currentAccessToken(), isNull);
  });
}
