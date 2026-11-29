import 'package:flutter/material.dart';

import '../../../core/network/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/login_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final ApiClient _api = ApiClient();

  bool _checking = false;
  int _tapCount = 0;

  String _status = 'لم يتم فحص الاتصال بعد';

  // اختبار استجابة الأزرار
  void _testButton() {
    debugPrint('KHADAMAT: Test button pressed');

    setState(() {
      _tapCount++;
      _status = 'نجح اختبار الزر! عدد الضغطات: $_tapCount';
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('تم استقبال الضغط بنجاح'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  // فحص الاتصال الحقيقي بخادم Django
  Future<void> _checkConnection() async {
    if (_checking) return;

    debugPrint('KHADAMAT: Connection button pressed');

    setState(() {
      _checking = true;
      _status = 'جارٍ الاتصال بالخادم...';
    });

    try {
      final healthy = await _api.isBackendHealthy();

      if (!mounted) return;

      setState(() {
        _status = healthy
            ? 'تم الاتصال بخادم KHADAMAT بنجاح'
            : 'الخادم لم يجتز فحص الاتصال';
      });

      debugPrint('KHADAMAT: Backend healthy = $healthy');
    } catch (error) {
      debugPrint('KHADAMAT: Connection error: $error');

      if (!mounted) return;

      setState(() {
        _status = 'تعذر الاتصال بالخادم. تأكد من تشغيل Django وPostgreSQL.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
        });
      }
    }
  }

  // الانتقال إلى شاشة تسجيل الدخول
  Future<void> _openLogin() async {
    final email = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (context) => const LoginScreen()),
    );

    if (!mounted || email == null) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('تم تسجيل الدخول بنجاح: $email'),
          duration: const Duration(seconds: 4),
        ),
      );
  }

  @override
  void dispose() {
    _api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final animationDuration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 450);

    return Scaffold(
      backgroundColor: AppColors.palladian,

      appBar: AppBar(title: const Text('خدمات'), centerTitle: true),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // الشعار الرسمي مع حركة ظهور
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(
                      begin: reduceMotion ? 1.0 : 0.0,
                      end: 1.0,
                    ),
                    duration: animationDuration,
                    curve: Curves.easeOutCubic,
                    builder: (context, progress, child) {
                      return Opacity(
                        opacity: progress,
                        child: Transform.translate(
                          offset: Offset(0, 16 * (1 - progress)),
                          child: child,
                        ),
                      );
                    },
                    child: Image.asset(
                      'assets/images/khadamat_logo.png',
                      width: 148,
                      height: 148,
                      fit: BoxFit.contain,
                      semanticLabel: 'شعار خدمات',
                    ),
                  ),

                  const SizedBox(height: 28),

                  // العنوان الرئيسي
                  Text(
                    'مرحبًا بك في خدمات',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'تجربة خدمات أسهل وأكثر تنظيمًا',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.blueFantastic,
                      height: 1.6,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // بطاقة حالة الاتصال بالخادم
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppColors.softWhite,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.oatmeal),
                    ),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.dns_outlined,
                          color: AppColors.blueFantastic,
                          size: 28,
                        ),

                        const SizedBox(height: 12),

                        const Text(
                          'حالة الاتصال',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: AppColors.abyssalBlue,
                          ),
                        ),

                        const SizedBox(height: 12),

                        AnimatedSwitcher(
                          duration: reduceMotion
                              ? Duration.zero
                              : const Duration(milliseconds: 250),
                          child: Text(
                            _status,
                            key: ValueKey<String>(_status),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 14,
                              height: 1.6,
                              color: AppColors.blueFantastic,
                            ),
                          ),
                        ),

                        if (_checking) ...[
                          const SizedBox(height: 20),
                          const CircularProgressIndicator(),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 28),

                  // الزر الرئيسي: تسجيل الدخول
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _openLogin,
                      icon: const Icon(Icons.login),
                      label: const Text(
                        'تسجيل الدخول',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // زر اختبار استجابة اللمس
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _testButton,
                      icon: const Icon(Icons.touch_app_outlined),
                      label: const Text('اختبار استجابة الزر'),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // زر فحص الاتصال الحقيقي بالخادم
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _checking ? null : _checkConnection,
                      icon: const Icon(Icons.wifi),
                      label: const Text('فحص الاتصال بالخادم'),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // عداد الاختبار المؤقت
                  Text(
                    'عدد الضغطات التجريبية: $_tapCount',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.blueFantastic,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
