// KHADAMAT CATALOG UI V1 — API parsing and request behavior.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khadamat_mobile/features/catalog/data/catalog_api.dart';

void main() {
  test('loads active sector JSON from the configured API', () async {
    final api = CatalogApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/catalog/sectors/');
        return http.Response(
          jsonEncode([
            {
              'id': 1,
              'name': 'التسويق والميديا',
              'slug': 'marketing-media',
              'description': '',
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(api.dispose);
    final sectors = await api.getSectors();
    expect(sectors.length, 1);
    expect(sectors.single.slug, 'marketing-media');
  });

  test('filters services by sector_id', () async {
    final api = CatalogApi(
      client: MockClient((request) async {
        expect(request.url.path, '/api/catalog/services/');
        expect(request.url.queryParameters['sector_id'], '2');
        return http.Response(
          jsonEncode([
            {
              'id': 7,
              'sector': 2,
              'sector_name': 'الإنتاج والتصميم',
              'name': 'الهوية البصرية',
              'slug': 'brand-identity',
              'short_description': '',
              'description': '',
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );
    addTearDown(api.dispose);
    final services = await api.getServices(sectorId: 2);
    expect(services.single.sectorId, 2);
    expect(services.single.slug, 'brand-identity');
  });

  test('unavailable service returns a friendly error', () async {
    final api = CatalogApi(
      client: MockClient((request) async {
        return http.Response('Not Found', 404);
      }),
    );
    addTearDown(api.dispose);
    await expectLater(api.getService(9999), throwsA(isA<CatalogFailure>()));
  });
}
