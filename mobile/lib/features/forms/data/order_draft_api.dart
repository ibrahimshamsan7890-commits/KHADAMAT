import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';
import '../../auth/data/auth_service.dart';
import 'form_schema_api.dart';

class DraftOrderFailure implements Exception {
  const DraftOrderFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class ServiceOrderDraft {
  const ServiceOrderDraft({
    required this.id,
    required this.serviceId,
    required this.versionId,
    required this.answers,
    required this.schema,
  });

  final int id;
  final int serviceId;
  final int versionId;
  final Map<String, dynamic> answers;
  final ServiceFormSchema schema;

  factory ServiceOrderDraft.fromJson(Map<String, dynamic> json) {
    final answers = json['answers'];
    final schema = json['schema'];
    if (json['id'] is! int ||
        json['service_id'] is! int ||
        json['form_version_id'] is! int ||
        answers is! Map ||
        schema is! Map) {
      throw const FormatException('Draft response is invalid');
    }
    return ServiceOrderDraft(
      id: json['id'] as int,
      serviceId: json['service_id'] as int,
      versionId: json['form_version_id'] as int,
      answers: Map<String, dynamic>.from(answers),
      schema: ServiceFormSchema.fromJson(Map<String, dynamic>.from(schema)),
    );
  }
}

/// Drafts use the existing verified JWT session; no tokens are sent in query URLs.
class ServiceOrderDraftApi {
  ServiceOrderDraftApi({
    http.Client? client,
    Future<String?> Function()? accessToken,
    Future<void> Function()? renewSession,
  }) : _client = client ?? http.Client(),
       _ownsClient = client == null,
       _accessToken = accessToken ?? _storedAccessToken,
       _renewSession = renewSession ?? _restoreCurrentSession;

  final http.Client _client;
  final bool _ownsClient;
  final Future<String?> Function() _accessToken;
  final Future<void> Function() _renewSession;

  static Future<String?> _storedAccessToken() =>
      const FlutterSecureStorage().read(key: 'khadamat_access_token');

  static Future<void> _restoreCurrentSession() async {
    final auth = AuthService();
    try {
      final email = await auth.restoreSession();
      if (email == null) {
        throw const DraftOrderFailure(
          'انتهت الجلسة. يرجى تسجيل الدخول مرة أخرى.',
        );
      }
    } finally {
      auth.dispose();
    }
  }

  Future<http.Response> _request(
    String method,
    String path, [
    Map<String, dynamic>? data,
  ]) async {
    final uri = Uri.parse('${ApiClient.baseUrl}$path');

    Future<http.Response> send(String token) {
      final request = http.Request(method, uri)
        ..headers.addAll({
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          if (data != null) 'Content-Type': 'application/json',
        });
      if (data != null) {
        request.body = jsonEncode(data);
      }
      return _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 15));
    }

    try {
      var token = await _accessToken();
      if (token == null || token.isEmpty) {
        throw const DraftOrderFailure('يرجى تسجيل الدخول لحفظ طلبك.');
      }
      var response = await send(token);
      if (response.statusCode == 401) {
        await _renewSession();
        token = await _accessToken();
        if (token == null || token.isEmpty) {
          throw const DraftOrderFailure('انتهت الجلسة. يرجى تسجيل الدخول.');
        }
        response = await send(token);
      }
      if (response.statusCode == 401 || response.statusCode == 403) {
        throw const DraftOrderFailure('يرجى تسجيل الدخول مجددًا.');
      }
      if (response.statusCode >= 500) {
        throw const DraftOrderFailure('تعذر حفظ الطلب حاليًا. حاول لاحقًا.');
      }
      return response;
    } on DraftOrderFailure {
      rethrow;
    } on TimeoutException {
      throw const DraftOrderFailure('انتهت مهلة الاتصال. أعد المحاولة.');
    } on SocketException {
      throw const DraftOrderFailure('تعذر الاتصال بالخادم.');
    } on http.ClientException {
      throw const DraftOrderFailure('تعذر الاتصال بالخادم.');
    }
  }

  static Map<String, dynamic> _object(http.Response response) {
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! Map) throw const FormatException('Object expected');
      return Map<String, dynamic>.from(data);
    } on FormatException {
      throw const DraftOrderFailure('استجابة الخادم غير صالحة.');
    } on TypeError {
      throw const DraftOrderFailure('استجابة الخادم غير صالحة.');
    }
  }

  Future<ServiceOrderDraft?> getForService(int serviceId) async {
    final response = await _request(
      'GET',
      '/api/orders/drafts/?service_id=$serviceId',
    );
    if (response.statusCode != 200) {
      throw const DraftOrderFailure('تعذر تحميل المسودة.');
    }
    try {
      final data = jsonDecode(utf8.decode(response.bodyBytes));
      if (data is! List) throw const FormatException('List expected');
      if (data.isEmpty) return null;
      return ServiceOrderDraft.fromJson(
        Map<String, dynamic>.from(data.first as Map),
      );
    } on FormatException {
      throw const DraftOrderFailure('استجابة المسودة غير صالحة.');
    } on TypeError {
      throw const DraftOrderFailure('استجابة المسودة غير صالحة.');
    }
  }

  Future<ServiceOrderDraft> start(int serviceId) async {
    final response = await _request('POST', '/api/orders/drafts/', {
      'service_id': serviceId,
    });
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw const DraftOrderFailure('تعذر بدء طلب هذه الخدمة.');
    }
    try {
      return ServiceOrderDraft.fromJson(_object(response));
    } on FormatException {
      throw const DraftOrderFailure('استجابة المسودة غير صالحة.');
    } on TypeError {
      throw const DraftOrderFailure('استجابة المسودة غير صالحة.');
    }
  }

  Future<ServiceOrderDraft> save(
    int draftId,
    Map<String, dynamic> answers,
  ) async {
    final response = await _request('PATCH', '/api/orders/drafts/$draftId/', {
      'answers': answers,
    });
    if (response.statusCode == 400) {
      throw const DraftOrderFailure('يرجى مراجعة البيانات المدخلة.');
    }
    if (response.statusCode != 200) {
      throw const DraftOrderFailure('تعذر حفظ المسودة.');
    }
    try {
      return ServiceOrderDraft.fromJson(_object(response));
    } on FormatException {
      throw const DraftOrderFailure('استجابة المسودة غير صالحة.');
    } on TypeError {
      throw const DraftOrderFailure('استجابة المسودة غير صالحة.');
    }
  }

  /// Submit only an already saved draft; the server validates all required fields.
  Future<ServiceOrderDraft> submit(int draftId) async {
    final response = await _request(
      'POST',
      '/api/orders/drafts/$draftId/submit/',
      {},
    );
    if (response.statusCode == 400) {
      throw const DraftOrderFailure(
        'يرجى استكمال بيانات الطلب المطلوبة قبل تقديمه.',
      );
    }
    if (response.statusCode == 404) {
      throw const DraftOrderFailure('لم يتم العثور على الطلب. أعد فتح الخدمة.');
    }
    if (response.statusCode != 200) {
      throw const DraftOrderFailure('تعذر تقديم الطلب. حاول مرة أخرى.');
    }
    final data = _object(response);
    if (data['status'] != 'submitted') {
      throw const DraftOrderFailure('تعذر تأكيد حالة الطلب.');
    }
    try {
      return ServiceOrderDraft.fromJson(data);
    } on FormatException {
      throw const DraftOrderFailure('استجابة الطلب غير صالحة.');
    } on TypeError {
      throw const DraftOrderFailure('استجابة الطلب غير صالحة.');
    }
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
