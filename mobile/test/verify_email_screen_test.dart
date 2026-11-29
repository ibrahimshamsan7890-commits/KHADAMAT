import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:khadamat_mobile/features/auth/presentation/verify_email_screen.dart';

void main() {
  testWidgets('Verification screen shows six-digit input and resend', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: VerifyEmailScreen(email: 'test@example.com')),
    );

    expect(find.text('تأكيد البريد الإلكتروني'), findsOneWidget);
    expect(find.text('إعادة إرسال رمز التأكيد'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
  });

  testWidgets('Empty verification token is rejected locally', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: VerifyEmailScreen(email: 'test@example.com')),
    );
    final submit = find.text('تأكيد البريد');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pump();
    expect(find.text('أدخل رمز التأكيد المكوّن من 6 أرقام.'), findsOneWidget);
  });
}
