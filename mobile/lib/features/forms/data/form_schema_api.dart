import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../core/network/api_client.dart';

class FormSchemaFailure implements Exception {
  const FormSchemaFailure(this.message);
  final String message;

  @override
  String toString() => message;
}

class ServiceFormSchema {
  const ServiceFormSchema({
    required this.serviceId,
    required this.version,
    required this.title,
    required this.sections,
  });

  final int serviceId;
  final int version;
  final String title;
  final List<ServiceFormSection> sections;

  factory ServiceFormSchema.fromJson(Map<String, dynamic> data) {
    final serviceId = data['service_id'];
    final version = data['version'];
    final title = data['title'];
    final sections = data['sections'];
    if (serviceId is! int ||
        version is! int ||
        title is! String ||
        sections is! List) {
      throw const FormatException('Invalid published form schema');
    }
    return ServiceFormSchema(
      serviceId: serviceId,
      version: version,
      title: title,
      sections: sections
          .map(
            (entry) => ServiceFormSection.fromJson(
              Map<String, dynamic>.from(entry as Map),
            ),
          )
          .toList(growable: false),
    );
  }
}

class ServiceFormSection {
  const ServiceFormSection({
    required this.title,
    required this.description,
    required this.fields,
  });

  final String title;
  final String description;
  final List<ServiceFormField> fields;

  factory ServiceFormSection.fromJson(Map<String, dynamic> json) {
    final title = json['title'];
    final fields = json['fields'];
    if (title is! String || fields is! List) {
      throw const FormatException('Invalid form section');
    }
    return ServiceFormSection(
      title: title,
      description: json['description'] is String
          ? json['description'] as String
          : '',
      fields: fields
          .map(
            (entry) => ServiceFormField.fromJson(
              Map<String, dynamic>.from(entry as Map),
            ),
          )
          .toList(growable: false),
    );
  }
}

class ServiceFormOption {
  const ServiceFormOption(this.value, this.label);
  final String value;
  final String label;

  factory ServiceFormOption.fromJson(Map<String, dynamic> json) {
    final value = json['value'];
    final label = json['label'];
    if (value is! String || label is! String) {
      throw const FormatException('Invalid form option');
    }
    return ServiceFormOption(value, label);
  }
}

class ServiceFormField {
  const ServiceFormField({
    required this.key,
    required this.label,
    required this.type,
    required this.required,
    required this.helpText,
    required this.placeholder,
    required this.options,
  });

  final String key;
  final String label;
  final String type;
  final bool required;
  final String helpText;
  final String placeholder;
  final List<ServiceFormOption> options;

  factory ServiceFormField.fromJson(Map<String, dynamic> json) {
    final key = json['key'];
    final label = json['label'];
    final type = json['type'];
    final required = json['required'];
    final options = json['options'];
    if (key is! String ||
        label is! String ||
        type is! String ||
        required is! bool ||
        options is! List) {
      throw const FormatException('Invalid form field');
    }
    return ServiceFormField(
      key: key,
      label: label,
      type: type,
      required: required,
      helpText: json['help_text'] is String ? json['help_text'] as String : '',
      placeholder: json['placeholder'] is String
          ? json['placeholder'] as String
          : '',
      options: options
          .map(
            (entry) => ServiceFormOption.fromJson(
              Map<String, dynamic>.from(entry as Map),
            ),
          )
          .toList(growable: false),
    );
  }
}

/// Read-only client. This stage never sends customer answers to the backend.
class ServiceFormApi {
  ServiceFormApi({http.Client? client})
    : _client = client ?? http.Client(),
      _ownsClient = client == null;

  final http.Client _client;
  final bool _ownsClient;

  Future<ServiceFormSchema?> getPublished(int serviceId) async {
    final uri = Uri.parse(
      '${ApiClient.baseUrl}/api/forms/services/$serviceId/',
    );
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/json'})
          .timeout(const Duration(seconds: 12));
      if (response.statusCode == 404) return null;
      if (response.statusCode != 200) {
        throw const FormSchemaFailure('تعذر تحميل نموذج الخدمة من الخادم.');
      }
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map) {
        throw const FormatException('Expected form object');
      }
      final form = ServiceFormSchema.fromJson(
        Map<String, dynamic>.from(decoded),
      );
      if (form.serviceId != serviceId) {
        throw const FormatException('Service ID mismatch');
      }
      return form;
    } on FormSchemaFailure {
      rethrow;
    } on TimeoutException {
      throw const FormSchemaFailure('انتهت مهلة الاتصال بالخادم.');
    } on SocketException {
      throw const FormSchemaFailure('تعذر الاتصال بالخادم.');
    } on http.ClientException {
      throw const FormSchemaFailure('تعذر الاتصال بالخادم.');
    } on FormatException {
      throw const FormSchemaFailure('صيغة بيانات النموذج غير صالحة.');
    } on TypeError {
      throw const FormSchemaFailure('صيغة بيانات النموذج غير صالحة.');
    }
  }

  void dispose() {
    if (_ownsClient) _client.close();
  }
}
