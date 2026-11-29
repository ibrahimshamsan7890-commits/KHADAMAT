import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khadamat_mobile/features/auth/data/auth_service.dart';

void main() {
  test('registration uses only Django-supported fields', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/accounts/register-code/');
      expect(jsonDecode(request.body), {
        'email': 'test@example.com',
        'password': 'StrongTestPassword!123',
      });
      return http.Response(
        jsonEncode({'detail': 'Account created. Check your email.'}),
        201,
      );
    });
    final service = AuthService(client: client);
    addTearDown(service.dispose);
    await service.register(
      email: 'TEST@EXAMPLE.COM',
      password: 'StrongTestPassword!123',
      confirmPassword: 'StrongTestPassword!123',
    );
  });

  test('registration rejects mismatched passwords without HTTP', () async {
    var requestWasSent = false;
    final client = MockClient((request) async {
      requestWasSent = true;
      return http.Response('{}', 201);
    });
    final service = AuthService(client: client);
    addTearDown(service.dispose);
    await expectLater(
      service.register(
        email: 'test@example.com',
        password: 'one',
        confirmPassword: 'two',
      ),
      throwsA(isA<AuthFailure>()),
    );
    expect(requestWasSent, isFalse);
  });

  test('email verification sends six digit code to Django', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/accounts/verify-email-code/');
      expect(jsonDecode(request.body), {
        'email': 'test@example.com',
        'code': '012345',
      });
      return http.Response('{}', 200);
    });
    final service = AuthService(client: client);
    addTearDown(service.dispose);
    await service.verifyEmail(email: 'test@example.com', code: ' 012345 ');
  });

  test('resend verification uses the intended endpoint', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/accounts/resend-verification-code/');
      expect(jsonDecode(request.body), {'email': 'test@example.com'});
      return http.Response('{}', 200);
    });
    final service = AuthService(client: client);
    addTearDown(service.dispose);
    await service.resendEmailVerification('TEST@example.com');
  });

  test('password reset request uses the intended endpoint', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/accounts/password-reset/request/');
      expect(jsonDecode(request.body), {'email': 'test@example.com'});
      return http.Response('{}', 200);
    });
    final service = AuthService(client: client);
    addTearDown(service.dispose);
    await service.requestPasswordReset('test@example.com');
  });

  test('password reset confirm sends UID, token, and passwords', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/accounts/password-reset/confirm/');
      expect(jsonDecode(request.body), {
        'uid': 'sample-uid',
        'token': 'sample-token',
        'new_password': 'NewStrongPassword!123',
        'confirm_password': 'NewStrongPassword!123',
      });
      return http.Response('{}', 200);
    });
    final service = AuthService(client: client);
    addTearDown(service.dispose);
    await service.confirmPasswordReset(
      uid: 'sample-uid',
      token: 'sample-token',
      newPassword: 'NewStrongPassword!123',
      confirmPassword: 'NewStrongPassword!123',
    );
  });
}
