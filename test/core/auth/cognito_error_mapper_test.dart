// AUTH-06/07. Supuestos (S1/S4) en test/e2e/test-matrices/auth-cognito.md:
// `mapCognitoException(Object) -> AuthErrorCode` en cognito_auth_repository.dart.
import 'dart:io';

import 'package:amazon_cognito_identity_dart_2/cognito.dart';
import 'package:coffee_passport_app/core/auth/auth_repository.dart';
import 'package:coffee_passport_app/core/auth/cognito_auth_repository.dart';
import 'package:flutter_test/flutter_test.dart';

CognitoClientException _ex(String code) =>
    CognitoClientException('x', code: code);

void main() {
  const cases = <String, AuthErrorCode>{
    'NotAuthorizedException': AuthErrorCode.invalidCredentials,
    'UserNotFoundException': AuthErrorCode.invalidCredentials,
    'UserNotConfirmedException': AuthErrorCode.userNotConfirmed,
    'CodeMismatchException': AuthErrorCode.codeMismatch,
    'ExpiredCodeException': AuthErrorCode.expiredCode,
    'LimitExceededException': AuthErrorCode.limitExceeded,
    'TooManyRequestsException': AuthErrorCode.limitExceeded,
    'InvalidPasswordException': AuthErrorCode.invalidPassword,
    'SomethingNewException': AuthErrorCode.unknown,
  };

  cases.forEach((code, expected) {
    test('AUTH-06 $code -> $expected', () {
      expect(mapCognitoException(_ex(code)), expected);
    });
  });

  test('AUTH-04 error de socket -> network', () {
    expect(
      mapCognitoException(const SocketException('sin red')),
      AuthErrorCode.network,
    );
  });

  test('AUTH-05 objeto arbitrario -> unknown', () {
    expect(mapCognitoException(StateError('boom')), AuthErrorCode.unknown);
  });

  test('AUTH-07 usuario inexistente y contraseña mala son indistinguibles', () {
    expect(
      mapCognitoException(_ex('UserNotFoundException')),
      mapCognitoException(_ex('NotAuthorizedException')),
    );
  });
}
