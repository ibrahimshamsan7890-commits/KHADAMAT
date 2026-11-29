// KHADAMAT CATALOG UI V1 — public, read-only catalog API.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';

class CatalogFailure implements Exception {
  const CatalogFailure(this.message);
  final String message;
  @override
  String toString() => message;
}

class CatalogSector {
  const CatalogSector({
    required this.id,
    required this.name,
    required this.slug,
    required this.description,
  });

  final int id;
  final String name;
  final String slug;
  final String description;

  factory CatalogSector.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final name = json['name'];
    final slug = json['slug'];
    if (id is! int || name is! String || slug is! String) {
      throw const FormatException('Invalid sector format');
    }
    return CatalogSector(
      id: id,
      name: name,
      slug: slug,
      description: json['description'] is String
          ? json['description'] as String
          : '',
    );
  }
}

class CatalogService {
  const CatalogService({
    required this.id,
    required this.sectorId,
    required this.sectorName,
    required this.name,
    required this.slug,
    required this.shortDescription,
    required this.description,
  });

  final int id;
  final int sectorId;
  final String sectorName;
  final String name;
  final String slug;
  final String shortDescription;
  final String description;

  factory CatalogService.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final sector = json['sector'];
    final name = json['name'];
    final slug = json['slug'];
    if (id is! int || sector is! int || name is! String || slug is! String) {
      throw const FormatException('Invalid service format');
    }
    String optional(String key) =>
        json[key] is String ? json[key] as String : '';
    return CatalogService(
      id: id,
      sectorId: sector,
      sectorName: optional('sector_name'),
      name: name,
      slug: slug,
      shortDescription: optional('short_description'),
      description: optional('description'),
    );
  }
}

class CatalogApi {
  CatalogApi({http.Client? client}) : _client = client ?? http.Client();
  final http.Client _client;

  Uri _url(String path, [Map<String, String>? query]) {
    final base = Uri.parse('${ApiClient.baseUrl}$path');
    return query == null ? base : base.replace(queryParameters: query);
  }

  Future<dynamic> _get(Uri uri) async {
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 404) {
        throw const CatalogFailure('هذا المحتوى لم يعد متاحًا.');
      }
      if (response.statusCode != 200) {
        throw const CatalogFailure(
          'تعذر تحميل الخدمات من الخادم. حاول مجددًا.',
        );
      }
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on CatalogFailure {
      rethrow;
    } on TimeoutException {
      throw const CatalogFailure('انتهت مهلة الاتصال. تأكد من تشغيل الخادم.');
    } on SocketException {
      throw const CatalogFailure('تعذر الاتصال بالخادم. تحقق من الشبكة.');
    } on http.ClientException {
      throw const CatalogFailure('تعذر الاتصال بالخادم. حاول مجددًا.');
    } on FormatException {
      throw const CatalogFailure('استجابة الخادم غير صالحة.');
    }
  }

  Future<List<CatalogSector>> getSectors() async {
    try {
      final result = await _get(_url('/api/catalog/sectors/'));
      if (result is! List) {
        throw const FormatException('Sectors must be a list');
      }
      return result
          .map(
            (item) =>
                CatalogSector.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(growable: false);
    } on CatalogFailure {
      rethrow;
    } on FormatException {
      throw const CatalogFailure('تعذر قراءة بيانات القطاعات.');
    } on TypeError {
      throw const CatalogFailure('تعذر قراءة بيانات القطاعات.');
    }
  }

  Future<List<CatalogService>> getServices({int? sectorId}) async {
    try {
      final result = await _get(
        _url(
          '/api/catalog/services/',
          sectorId == null ? null : {'sector_id': '$sectorId'},
        ),
      );
      if (result is! List) {
        throw const FormatException('Sectors must be a list');
      }
      return result
          .map(
            (item) =>
                CatalogService.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(growable: false);
    } on CatalogFailure {
      rethrow;
    } on FormatException {
      throw const CatalogFailure('تعذر قراءة بيانات الخدمات.');
    } on TypeError {
      throw const CatalogFailure('تعذر قراءة بيانات الخدمات.');
    }
  }

  Future<CatalogService> getService(int id) async {
    try {
      final result = await _get(_url('/api/catalog/services/$id/'));
      if (result is! Map) {
        throw const FormatException('Service must be an object');
      }
      return CatalogService.fromJson(Map<String, dynamic>.from(result));
    } on CatalogFailure {
      rethrow;
    } on FormatException {
      throw const CatalogFailure('تعذر قراءة تفاصيل الخدمة.');
    } on TypeError {
      throw const CatalogFailure('تعذر قراءة تفاصيل الخدمة.');
    }
  }

  void dispose() => _client.close();
}
