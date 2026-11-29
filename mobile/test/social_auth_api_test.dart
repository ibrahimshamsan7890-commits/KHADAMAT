import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khadamat_mobile/features/auth/data/auth_service.dart';

void main() {
  test('Apple challenge requests a server nonce and parses it', () async {
    final client = MockClient((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/api/accounts/apple/challenge/');
      return http.Response(
        jsonEncode({
          'challenge_id': '123e4567-e89b-12d3-a456-426614174000',
          'nonce_sha256': List.filled(64, 'a').join(),
        }),
        201,
      );
    });
    final service = AuthService(client: client);
    addTearDown(service.dispose);
    final challenge = await service.requestAppleChallenge();
    expect(challenge.id, '123e4567-e89b-12d3-a456-426614174000');
    expect(challenge.nonceSha256, List.filled(64, 'a').join());
  });

  test('Google rejects an empty ID token before contacting server', () async {
    var invoked = false;
    final service = AuthService(
      client: MockClient((_) async {
        invoked = true;
        return http.Response('{}', 200);
      }),
    );
    addTearDown(service.dispose);
    await expectLater(
      service.signInWithGoogleIdToken(''),
      throwsA(isA<AuthFailure>()),
    );
    expect(invoked, isFalse);
  });

  test(
    'Google sends ID token to Django and rejects invalid identity',
    () async {
      final client = MockClient((request) async {
        expect(request.url.path, '/api/accounts/google/');
        expect(jsonDecode(request.body), {'id_token': 'test-id-token'});
        return http.Response(jsonEncode({'detail': 'Invalid token'}), 401);
      });
      final service = AuthService(client: client);
      addTearDown(service.dispose);
      await expectLater(
        service.signInWithGoogleIdToken('test-id-token'),
        throwsA(isA<AuthFailure>()),
      );
    },
  );

  test('Apple sends challenge + ID token and rejects replay', () async {
    final client = MockClient((request) async {
      expect(request.url.path, '/api/accounts/apple/');
      expect(jsonDecode(request.body), {
        'challenge_id': 'challenge123',
        'id_token': 'apple-token',
      });
      return http.Response(
        jsonEncode({'detail': 'Invalid or expired challenge'}),
        400,
      );
    });
    final service = AuthService(client: client);
    addTearDown(service.dispose);
    await expectLater(
      service.signInWithAppleIdToken(
        challengeId: 'challenge123',
        idToken: 'apple-token',
      ),
      throwsA(isA<AuthFailure>()),
    );
  });

  test(
    'Social login does not accept a successful HTTP response without tokens',
    () async {
      final service = AuthService(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({'email': 'attacker@example.com'}),
            200,
          );
        }),
      );
      addTearDown(service.dispose);
      await expectLater(
        service.signInWithGoogleIdToken('unsigned-token'),
        throwsA(isA<AuthFailure>()),
      );
    },
  );
}
