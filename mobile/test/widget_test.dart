import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:khadamat_mobile/features/auth/presentation/login_screen.dart';
import 'package:khadamat_mobile/features/home/presentation/home_screen.dart';
import 'package:khadamat_mobile/features/welcome/presentation/welcome_screen.dart';

void main() {
  testWidgets('Welcome shows the official logo and primary button', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(MaterialApp(home: WelcomeScreen(onStart: () {})));
    expect(find.text('خدمات'), findsOneWidget);
    expect(find.text('كل خدماتك في مكان واحد'), findsOneWidget);
    expect(find.text('ابدأ الآن'), findsOneWidget);
    expect(
      find.image(const AssetImage('assets/images/khadamat_logo.png')),
      findsOneWidget,
    );
  });

  testWidgets('Welcome can open the new login screen', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => WelcomeScreen(
            onStart: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const LoginScreen()),
            ),
          ),
        ),
      ),
    );

    final startButton = find.text('ابدأ الآن');
    await tester.ensureVisible(startButton);
    await tester.pumpAndSettle();
    await tester.tap(startButton);
    await tester.pumpAndSettle();

    expect(find.text('أهلًا بعودتك'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(2));
    expect(find.text('إنشاء حساب جديد'), findsOneWidget);
  });

  testWidgets('Create account opens the registration form', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    final register = find.text('إنشاء حساب جديد');
    await tester.ensureVisible(register);
    await tester.pumpAndSettle();
    await tester.tap(register);
    await tester.pumpAndSettle();
    expect(find.text('ابدأ رحلتك مع خدمات'), findsOneWidget);
    expect(find.byType(TextFormField), findsNWidgets(3));
  });

  testWidgets('Developer home still responds to taps', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: HomeScreen()));
    expect(find.text('عدد الضغطات التجريبية: 0'), findsOneWidget);
    final button = find.text('اختبار استجابة الزر');
    await tester.ensureVisible(button);
    await tester.pumpAndSettle();
    await tester.tap(button);
    await tester.pump();
    expect(find.text('عدد الضغطات التجريبية: 1'), findsOneWidget);
  });
}
