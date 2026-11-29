// KHADAMAT CATALOG UI V1 — customer navigation smoke test.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khadamat_mobile/features/catalog/data/catalog_api.dart';
import 'package:khadamat_mobile/features/customer/presentation/customer_shell.dart';

void main() {
  testWidgets('customer starts on sectors and can open account tab', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/catalog/sectors/') {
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
      }
      if (request.url.path == '/api/catalog/services/') {
        return http.Response(
          jsonEncode([
            {
              'id': 7,
              'sector': 1,
              'sector_name': 'التسويق والميديا',
              'name': 'إدارة وسائل التواصل الاجتماعي',
              'slug': 'social-media-management',
              'short_description': '',
              'description': '',
            },
          ]),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      return http.Response('{}', 404);
    });
    final api = CatalogApi(client: client);
    addTearDown(api.dispose);
    var loggedOut = false;
    await tester.pumpWidget(
      MaterialApp(
        home: CustomerShell(
          email: 'tester@example.com',
          catalogApi: api,
          onLogout: () async {
            loggedOut = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('اكتشف خدماتنا'), findsOneWidget);
    expect(find.text('التسويق والميديا'), findsOneWidget);
    await tester.tap(find.text('حسابي'));
    await tester.pumpAndSettle();
    expect(find.text('tester@example.com'), findsOneWidget);
    await tester.tap(find.text('تسجيل الخروج'));
    await tester.pumpAndSettle();
    expect(loggedOut, isTrue);
  });
}
