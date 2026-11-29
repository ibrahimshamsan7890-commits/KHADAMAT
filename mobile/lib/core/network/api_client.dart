import 'dart:convert';

import 'package:http/http.dart' as http;

class ApiClient {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  final http.Client _client;

  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  Future<bool> isBackendHealthy() async {
    final uri = Uri.parse('$baseUrl/api/health/');

    final response = await _client.get(uri).timeout(const Duration(seconds: 8));

    if (response.statusCode != 200) {
      return false;
    }

    final data = jsonDecode(response.body);

    return data is Map<String, dynamic> && data['status'] == 'ok';
  }

  void close() {
    _client.close();
  }
}
