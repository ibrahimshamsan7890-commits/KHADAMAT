import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:khadamat_mobile/features/forms/data/form_schema_api.dart';
import 'package:khadamat_mobile/features/forms/data/order_draft_api.dart';
import 'package:khadamat_mobile/features/forms/presentation/service_form_preview.dart';

final _schema = {
  'id': 1,
  'template_id': 1,
  'service_id': 1,
  'version': 1,
  'title': 'متطلبات إدارة وسائل التواصل الاجتماعي',
  'sections': [
    {
      'id': 1,
      'title': 'معلومات النشاط',
      'description': '',
      'fields': [
        {
          'id': 1,
          'key': 'business_name',
          'label': 'اسم النشاط أو المشروع',
          'type': 'text',
          'required': true,
          'help_text': '',
          'placeholder': '',
          'options': [],
        },
        {
          'id': 2,
          'key': 'platforms',
          'label': 'المنصات المطلوبة',
          'type': 'multi_select',
          'required': true,
          'help_text': '',
          'placeholder': '',
          'options': [
            {'value': 'instagram', 'label': 'إنستغرام'},
            {'value': 'snapchat', 'label': 'سناب شات'},
          ],
        },
      ],
    },
  ],
};

Map<String, dynamic> _draft({Map<String, dynamic> answers = const {}}) => {
  'id': 12,
  'service_id': 1,
  'form_version_id': 1,
  'status': 'draft',
  'answers': answers,
  'schema': _schema,
};

// Test JSON fixtures use explicit UTF-8 bytes because they include Arabic text.
// package:http Response(String, ...) may default to Latin-1 without a JSON
// content-type header, causing the mock server to fail before UI rendering.
http.Response _jsonResponse(Object data, int statusCode) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  statusCode,
  headers: const {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  test('published form API retains real version and field keys', () async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/api/forms/services/1/');
      return _jsonResponse(_schema, 200);
    });
    addTearDown(client.close);
    final api = ServiceFormApi(client: client);
    final schema = await api.getPublished(1);
    expect(schema?.version, 1);
    expect(schema?.sections.single.fields.first.key, 'business_name');
  });

  testWidgets('Arabic and English text is displayed and saved as a draft', (
    tester,
  ) async {
    Map<String, dynamic>? savedAnswers;
    final client = MockClient((request) async {
      if (request.url.path == '/api/forms/services/1/') {
        return _jsonResponse(_schema, 200);
      }
      if (request.url.path == '/api/orders/drafts/' &&
          request.method == 'GET') {
        return _jsonResponse([], 200);
      }
      if (request.url.path == '/api/orders/drafts/' &&
          request.method == 'POST') {
        return _jsonResponse(_draft(), 201);
      }
      if (request.url.path == '/api/orders/drafts/12/' &&
          request.method == 'PATCH') {
        savedAnswers = Map<String, dynamic>.from(
          (jsonDecode(request.body) as Map)['answers'] as Map,
        );
        return _jsonResponse(_draft(answers: savedAnswers!), 200);
      }
      return _jsonResponse({}, 404);
    });
    addTearDown(client.close);
    final formApi = ServiceFormApi(client: client);
    final draftApi = ServiceOrderDraftApi(
      client: client,
      accessToken: () async => 'test-jwt',
      renewSession: () async {},
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ServiceFormEntry(
            serviceId: 1,
            api: formApi,
            draftApi: draftApi,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('فتح نموذج المتطلبات'));
    await tester.pumpAndSettle();
    expect(find.text('اسم النشاط أو المشروع *'), findsOneWidget);
    expect(find.text('Instagram'), findsOneWidget);

    final arabicText = 'متجر النور Light Store';
    await tester.enterText(find.byType(TextFormField).first, arabicText);
    await tester.pump();
    expect(find.text(arabicText), findsOneWidget);

    await tester.ensureVisible(find.text('Instagram'));
    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();
    final selectedChip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Instagram'),
    );
    expect(selectedChip.selected, isTrue);

    await tester.ensureVisible(find.text('حفظ المسودة'));
    await tester.tap(find.text('حفظ المسودة'));
    await tester.pumpAndSettle();
    expect(savedAnswers, isNotNull);
    expect(savedAnswers?['business_name'], arabicText);
    expect(savedAnswers?['platforms'], contains('instagram'));
    expect(find.text('تم حفظ المسودة بنجاح.'), findsOneWidget);
  });

  testWidgets('previous draft answers are restored for editing', (
    tester,
  ) async {
    final client = MockClient((request) async {
      if (request.url.path == '/api/forms/services/1/') {
        return _jsonResponse(_schema, 200);
      }
      if (request.url.path == '/api/orders/drafts/' &&
          request.method == 'GET') {
        return _jsonResponse([
          _draft(
            answers: {
              'business_name': 'نشاط عربي',
              'platforms': ['snapchat'],
            },
          ),
        ], 200);
      }
      return _jsonResponse({}, 404);
    });
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ServiceFormEntry(
            serviceId: 1,
            api: ServiceFormApi(client: client),
            draftApi: ServiceOrderDraftApi(
              client: client,
              accessToken: () async => 'test-jwt',
              renewSession: () async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('فتح نموذج المتطلبات'));
    await tester.pumpAndSettle();
    expect(find.text('نشاط عربي'), findsOneWidget);
    final selectedChip = tester.widget<FilterChip>(
      find.widgetWithText(FilterChip, 'Snapchat'),
    );
    expect(selectedChip.selected, isTrue);
  });

  testWidgets('missing form does not offer a request action', (tester) async {
    final client = MockClient((request) async => _jsonResponse({}, 404));
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ServiceFormEntry(
            serviceId: 11,
            api: ServiceFormApi(client: client),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('سيتم توفير متطلبات هذه الخدمة قريبًا.'), findsOneWidget);
    expect(find.text('فتح نموذج المتطلبات'), findsNothing);
  });

  testWidgets('a complete draft is submitted only after customer confirmation', (
    tester,
  ) async {
    var submitCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/forms/services/1/') {
        return _jsonResponse(_schema, 200);
      }
      if (request.url.path == '/api/orders/drafts/' &&
          request.method == 'GET') {
        return _jsonResponse([], 200);
      }
      if (request.url.path == '/api/orders/drafts/' &&
          request.method == 'POST') {
        return _jsonResponse(_draft(), 201);
      }
      if (request.url.path == '/api/orders/drafts/12/' &&
          request.method == 'PATCH') {
        return _jsonResponse(
          _draft(
            answers: Map<String, dynamic>.from(
              (jsonDecode(request.body) as Map)['answers'] as Map,
            ),
          ),
          200,
        );
      }
      if (request.url.path == '/api/orders/drafts/12/submit/' &&
          request.method == 'POST') {
        submitCalls++;
        return _jsonResponse({..._draft(), 'status': 'submitted'}, 200);
      }
      return _jsonResponse({}, 404);
    });
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ServiceFormEntry(
            serviceId: 1,
            api: ServiceFormApi(client: client),
            draftApi: ServiceOrderDraftApi(
              client: client,
              accessToken: () async => 'test-jwt',
              renewSession: () async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('فتح نموذج المتطلبات'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextFormField).first,
      'متجر النور Light Store',
    );
    await tester.ensureVisible(find.text('Instagram'));
    await tester.tap(find.text('Instagram'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('تقديم الطلب'));
    await tester.tap(find.text('تقديم الطلب'));
    await tester.pumpAndSettle();
    expect(find.text('تأكيد تقديم الطلب'), findsOneWidget);
    expect(submitCalls, 0);
    await tester.tap(find.text('تأكيد الإرسال'));
    await tester.pumpAndSettle();
    expect(submitCalls, 1);
    expect(find.text('تم تقديم طلبك'), findsOneWidget);
    // A success dialog must not leave an indeterminate loading animation behind it.
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.textContaining('رقم الطلب: 12'), findsOneWidget);
    await tester.tap(find.text('حسنًا'));
    await tester.pumpAndSettle();
  });

  testWidgets('incomplete answers never call submit API', (tester) async {
    var submitCalls = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/forms/services/1/') {
        return _jsonResponse(_schema, 200);
      }
      if (request.url.path == '/api/orders/drafts/' &&
          request.method == 'GET') {
        return _jsonResponse([], 200);
      }
      if (request.url.path.endsWith('/submit/')) {
        submitCalls++;
      }
      return _jsonResponse({}, 404);
    });
    addTearDown(client.close);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ServiceFormEntry(
            serviceId: 1,
            api: ServiceFormApi(client: client),
            draftApi: ServiceOrderDraftApi(
              client: client,
              accessToken: () async => 'test-jwt',
              renewSession: () async {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('فتح نموذج المتطلبات'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('تقديم الطلب'));
    await tester.tap(find.text('تقديم الطلب'));
    await tester.pumpAndSettle();
    expect(submitCalls, 0);
    expect(find.text('هذا الحقل مطلوب'), findsWidgets);
    expect(find.text('تأكيد تقديم الطلب'), findsNothing);
  });
}
