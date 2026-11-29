import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// KHADAMAT auth API and encrypted local session storage.
/// Endpoint paths match the reviewed Django accounts.urls and views.
class AppleChallenge {
  const AppleChallenge({required this.id, required this.nonceSha256});

  final String id;
  final String nonceSha256;
}

class AuthService {
  AuthService({http.Client? client, FlutterSecureStorage? storage})
    : _client = client ?? http.Client(),
      _storage = storage ?? const FlutterSecureStorage();

  final http.Client _client;
  final FlutterSecureStorage _storage;

  static const _accessKey = 'khadamat_access_token';
  static const _refreshKey = 'khadamat_refresh_token';
  static const _completedKey = 'khadamat_onboarding_completed';

  Uri _url(String path) => Uri.parse('${ApiClient.baseUrl}$path');

  Future<bool> hasCompletedIntroduction() async {
    return await _storage.read(key: _completedKey) == 'true';
  }

  Future<void> markIntroductionCompleted() async {
    await _storage.write(key: _completedKey, value: 'true');
  }

  /// Returns a verified account email or null when signed out / revoked.
  /// A network failure throws instead of incorrectly treating offline as logout.
  Future<String?> restoreSession() async {
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);

    if ((access == null || access.isEmpty) &&
        (refresh == null || refresh.isEmpty)) {
      return null;
    }

    try {
      if (access != null && access.isNotEmpty) {
        final profile = await _fetchProfile(access);
        if (profile != null) return profile;
      }

      if (refresh == null || refresh.isEmpty) {
        await clearTokens();
        return null;
      }

      final response = await _client
          .post(
            _url('/api/accounts/token/refresh/'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({'refresh': refresh}),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 400 || response.statusCode == 401) {
        await clearTokens();
        return null;
      }

      if (response.statusCode != 200) {
        throw const AuthFailure('تعذر التحقق من الجلسة الحالية. أعد المحاولة.');
      }

      final result = _jsonObject(response.body);
      final newAccess = result['access'];
      final newRefresh = result['refresh'];

      if (newAccess is! String || newAccess.isEmpty) {
        throw const AuthFailure('استجابة تحديث الجلسة غير صالحة.');
      }

      // Simple JWT can rotate refresh tokens. Preserve the latest token.
      await _storage.write(key: _accessKey, value: newAccess);
      if (newRefresh is String && newRefresh.isNotEmpty) {
        await _storage.write(key: _refreshKey, value: newRefresh);
      }

      final profile = await _fetchProfile(newAccess);
      if (profile == null) {
        await clearTokens();
      }
      return profile;
    } on SocketException {
      throw const AuthFailure('تعذر الاتصال بالخادم. تأكد من الشبكة.');
    } on TimeoutException {
      throw const AuthFailure('انتهت مهلة الاتصال. أعد المحاولة.');
    } on http.ClientException {
      throw const AuthFailure('تعذر الاتصال بالخادم. أعد المحاولة.');
    } on FormatException {
      throw const AuthFailure('استجابة الخادم غير صالحة.');
    }
  }

  Future<String> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _client
          .post(
            _url('/api/accounts/token/'),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode({
              'email': email.trim().toLowerCase(),
              'password': password,
            }),
          )
          .timeout(const Duration(seconds: 10));

      if (response.statusCode == 401 || response.statusCode == 400) {
        throw const AuthFailure(
          'بيانات الدخول غير صحيحة أو الحساب لم يؤكد بريده الإلكتروني.',
        );
      }
      if (response.statusCode == 429) {
        throw const AuthFailure('محاولات كثيرة. حاول لاحقًا.');
      }
      if (response.statusCode != 200) {
        throw const AuthFailure('تعذر تسجيل الدخول. حاول مرة أخرى.');
      }

      final result = _jsonObject(response.body);
      final access = result['access'];
      final refresh = result['refresh'];
      if (access is! String ||
          access.isEmpty ||
          refresh is! String ||
          refresh.isEmpty) {
        throw const AuthFailure('لم يستلم التطبيق رموز جلسة صحيحة.');
      }

      final verifiedEmail = await _fetchProfile(access);
      if (verifiedEmail == null) {
        throw const AuthFailure('تعذر التحقق من الحساب.');
      }

      try {
        await _storage.write(key: _accessKey, value: access);
        await _storage.write(key: _refreshKey, value: refresh);
      } catch (_) {
        try {
          await clearTokens();
        } catch (_) {}
        throw const AuthFailure('تعذر حفظ الجلسة بصورة آمنة.');
      }

      return verifiedEmail;
    } on SocketException {
      throw const AuthFailure('تعذر الوصول إلى خادم خدمات.');
    } on TimeoutException {
      throw const AuthFailure('انتهت مهلة الاتصال. حاول مجددًا.');
    } on http.ClientException {
      throw const AuthFailure('حدث خطأ أثناء الاتصال بالشبكة.');
    } on FormatException {
      throw const AuthFailure('تعذر قراءة استجابة الخادم.');
    }
  }

  /// Creates an unverified account. Confirmation is checked locally;
  /// Django's UserRegistrationSerializer accepts email and password only.
  Future<void> register({
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    if (password != confirmPassword) {
      throw const AuthFailure('كلمتا المرور غير متطابقتين.');
    }

    final response = await _postJson('/api/accounts/register-code/', {
      'email': email.trim().toLowerCase(),
      'password': password,
    }, const Duration(seconds: 12));

    if (response.statusCode == 201) return;
    if (response.statusCode == 429) {
      throw const AuthFailure('محاولات كثيرة. حاول لاحقًا.');
    }
    if (response.statusCode == 400 || response.statusCode == 409) {
      throw AuthFailure(_registrationError(response.body));
    }
    throw const AuthFailure('تعذر إنشاء الحساب حاليًا. حاول مرة أخرى.');
  }

  /// Verify a six-digit one-time code sent to the specified email.
  Future<void> verifyEmail({
    required String email,
    required String code,
  }) async {
    final normalized = code.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(normalized)) {
      throw const AuthFailure('أدخل رمز التأكيد المكوّن من 6 أرقام.');
    }
    final response = await _postJson('/api/accounts/verify-email-code/', {
      'email': email.trim().toLowerCase(),
      'code': normalized,
    }, const Duration(seconds: 12));
    if (response.statusCode == 200) return;
    if (response.statusCode == 429) {
      throw const AuthFailure('محاولات كثيرة. حاول لاحقًا.');
    }
    if (response.statusCode == 400) {
      throw const AuthFailure(
        'الرمز غير صحيح أو انتهت صلاحيته أو استُنفدت محاولاته.',
      );
    }
    throw const AuthFailure('تعذر تأكيد البريد حاليًا.');
  }

  Future<void> resendEmailVerification(String email) async {
    final response = await _postJson(
      '/api/accounts/resend-verification-code/',
      {'email': email.trim().toLowerCase()},
      const Duration(seconds: 12),
    );
    if (response.statusCode == 200) return;
    if (response.statusCode == 429) {
      throw const AuthFailure('محاولات كثيرة. حاول لاحقًا.');
    }
    if (response.statusCode == 400) {
      throw const AuthFailure('تحقق من صيغة البريد الإلكتروني.');
    }
    throw const AuthFailure('تعذر طلب رمز جديد حاليًا.');
  }

  /// This endpoint replies generically even if the email does not exist.
  Future<void> requestPasswordReset(String email) async {
    final response = await _postJson('/api/accounts/password-reset/request/', {
      'email': email.trim().toLowerCase(),
    }, const Duration(seconds: 12));
    if (response.statusCode == 200) return;
    if (response.statusCode == 429) {
      throw const AuthFailure('محاولات كثيرة. حاول لاحقًا.');
    }
    if (response.statusCode == 400) {
      throw const AuthFailure('تحقق من صيغة البريد الإلكتروني.');
    }
    throw const AuthFailure('تعذر طلب إعادة تعيين كلمة المرور.');
  }

  Future<void> confirmPasswordReset({
    required String uid,
    required String token,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (newPassword != confirmPassword) {
      throw const AuthFailure('كلمتا المرور غير متطابقتين.');
    }
    if (uid.trim().isEmpty || token.trim().isEmpty) {
      throw const AuthFailure('بيانات رابط استعادة كلمة المرور ناقصة.');
    }
    final response = await _postJson('/api/accounts/password-reset/confirm/', {
      'uid': uid.trim(),
      'token': token.trim(),
      'new_password': newPassword,
      'confirm_password': confirmPassword,
    }, const Duration(seconds: 12));
    if (response.statusCode == 200) return;
    if (response.statusCode == 429) {
      throw const AuthFailure('محاولات كثيرة. حاول لاحقًا.');
    }
    if (response.statusCode == 400) {
      throw const AuthFailure(
        'رابط الاستعادة غير صالح، أو انتهت صلاحيته، أو كلمة المرور غير مقبولة.',
      );
    }
    throw const AuthFailure('تعذر تحديث كلمة المرور. حاول مرة أخرى.');
  }

  Future<http.Response> _postJson(
    String path,
    Map<String, String> data,
    Duration timeout,
  ) async {
    try {
      return await _client
          .post(
            _url(path),
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(data),
          )
          .timeout(timeout);
    } on SocketException {
      throw const AuthFailure('تعذر الاتصال بالخادم. تحقق من الشبكة.');
    } on TimeoutException {
      throw const AuthFailure('انتهت مهلة الاتصال بالخادم.');
    } on http.ClientException {
      throw const AuthFailure('حدث خطأ أثناء الاتصال بالخادم.');
    }
  }

  String _registrationError(String body) {
    // Translate only known backend fields; never display raw server errors.
    try {
      final data = _jsonObject(body);
      if (data.containsKey('email')) {
        return 'البريد الإلكتروني غير صالح أو مسجل مسبقًا.';
      }
      if (data.containsKey('password')) {
        return 'كلمة المرور غير مقبولة. استخدم كلمة مرور أقوى.';
      }
    } on FormatException {
      // Fall through to a generic error.
    }
    return 'تحقق من بيانات التسجيل وأعد المحاولة.';
  }

  Future<String?> _fetchProfile(String access) async {
    final response = await _client
        .get(
          _url('/api/accounts/me/'),
          headers: {'Authorization': 'Bearer $access'},
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode == 401 || response.statusCode == 403) {
      return null;
    }
    if (response.statusCode != 200) {
      throw const AuthFailure('تعذر التحقق من بيانات حسابك.');
    }

    final profile = _jsonObject(response.body);
    final email = profile['email'];
    if (email is! String || email.isEmpty) {
      throw const AuthFailure('استجابة بيانات الحساب غير صالحة.');
    }
    return email;
  }

  Future<void> clearTokens() async {
    await _storage.delete(key: _accessKey);
    await _storage.delete(key: _refreshKey);
  }

  /// Local logout always clears tokens. Backend blacklist is best effort;
  /// if the network is offline, server revocation is not guaranteed.
  Future<bool> logout() async {
    final access = await _storage.read(key: _accessKey);
    final refresh = await _storage.read(key: _refreshKey);
    var serverRevoked = false;

    if (refresh != null && refresh.isNotEmpty) {
      try {
        final response = await _client
            .post(
              _url('/api/accounts/logout/'),
              headers: {
                'Content-Type': 'application/json',
                if (access != null) 'Authorization': 'Bearer $access',
              },
              body: jsonEncode({'refresh': refresh}),
            )
            .timeout(const Duration(seconds: 8));
        serverRevoked = response.statusCode >= 200 && response.statusCode < 300;
      } catch (_) {
        // Still clear tokens so the device is immediately signed out.
      }
    }
    await clearTokens();
    return serverRevoked;
  }

  Map<String, dynamic> _jsonObject(String text) {
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('JSON object expected');
    }
    return decoded;
  }

  /// Google identity verification always happens on the Django server.
  Future<String> signInWithGoogleIdToken(String idToken) async {
    if (idToken.isEmpty) {
      throw const AuthFailure('لم يتم الحصول على رمز Google.');
    }
    final response = await _postJson('/api/accounts/google/', {
      'id_token': idToken,
    }, const Duration(seconds: 15));
    return _acceptSocialLogin(response, 'Google');
  }

  /// Request a short-lived Apple nonce from Django; do not generate your own.
  Future<AppleChallenge> requestAppleChallenge() async {
    final response = await _postJson(
      '/api/accounts/apple/challenge/',
      <String, String>{},
      const Duration(seconds: 15),
    );
    if (response.statusCode == 503) {
      throw const AuthFailure('لم يتم تفعيل Apple على الخادم بعد.');
    }
    if (response.statusCode == 429) {
      throw const AuthFailure('محاولات كثيرة. حاول لاحقًا.');
    }
    if (response.statusCode != 201) {
      throw const AuthFailure('تعذر بدء تسجيل الدخول عبر Apple.');
    }
    final data = _jsonObject(response.body);
    final id = data['challenge_id'];
    final nonce = data['nonce_sha256'];
    if (id is! String ||
        id.isEmpty ||
        nonce is! String ||
        !RegExp(r'^[a-fA-F0-9]{64}$').hasMatch(nonce)) {
      throw const AuthFailure('استجابة تحدي Apple غير صحيحة.');
    }
    return AppleChallenge(id: id, nonceSha256: nonce);
  }

  Future<String> signInWithAppleIdToken({
    required String challengeId,
    required String idToken,
  }) async {
    if (challengeId.isEmpty || idToken.isEmpty) {
      throw const AuthFailure('استجابة Apple غير مكتملة.');
    }
    final response = await _postJson('/api/accounts/apple/', {
      'challenge_id': challengeId,
      'id_token': idToken,
    }, const Duration(seconds: 15));
    return _acceptSocialLogin(response, 'Apple');
  }

  Future<String> _acceptSocialLogin(
    http.Response response,
    String provider,
  ) async {
    if (response.statusCode == 429) {
      throw const AuthFailure('محاولات كثيرة. حاول لاحقًا.');
    }
    if (response.statusCode == 503) {
      throw AuthFailure('خدمة $provider غير متاحة حاليًا.');
    }
    if (response.statusCode == 409 || response.statusCode == 422) {
      throw const AuthFailure(
        'الحساب موجود بطريقة تسجيل مختلفة. لا يمكن ربطه تلقائيًا.',
      );
    }
    if (response.statusCode == 403) {
      throw const AuthFailure('الحساب يحتاج لتأكيد البريد أو غير متاح.');
    }
    if (response.statusCode != 200) {
      throw AuthFailure('فشل التحقق من الهوية عبر $provider.');
    }
    final data = _jsonObject(response.body);
    final access = data['access'];
    final refresh = data['refresh'];
    if (access is! String ||
        access.isEmpty ||
        refresh is! String ||
        refresh.isEmpty) {
      throw const AuthFailure('لم يصدر الخادم جلسة صالحة.');
    }
    final email = await _fetchProfile(access);
    if (email == null) {
      throw const AuthFailure('تعذر جلب بيانات المستخدم المؤكد.');
    }
    try {
      await _storage.write(key: _accessKey, value: access);
      await _storage.write(key: _refreshKey, value: refresh);
    } catch (_) {
      await clearTokens();
      throw const AuthFailure('تعذر تخزين الجلسة بصورة آمنة.');
    }
    return email;
  }

  void dispose() => _client.close();
}
