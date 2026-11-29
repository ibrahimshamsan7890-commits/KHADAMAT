import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/auth_service.dart';

/// Development-compatible password reset UI. The current Django endpoint
/// expects UID + signed token from the reset email; no secrets are logged.
class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({super.key});

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  final _auth = AuthService();
  final _email = TextEditingController();
  final _link = TextEditingController();
  final _uid = TextEditingController();
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _requested = false;
  bool _busy = false;
  String? _message;
  String? _error;

  Future<void> _requestReset() async {
    if (_busy ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) {
      setState(() => _error = 'أدخل بريدًا إلكترونيًا صحيحًا.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await _auth.requestPasswordReset(_email.text);
      if (!mounted) return;
      setState(() {
        _requested = true;
        _message = 'إذا كان الحساب مؤهلًا، ستصلك تعليمات الاستعادة على البريد.';
      });
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _readResetLink() {
    final url = Uri.tryParse(_link.text.trim());
    if (url == null ||
        !url.hasScheme ||
        (url.scheme != 'https' && url.scheme != 'http')) {
      setState(() => _error = 'الرابط الذي تم لصقه غير صالح.');
      return;
    }
    // Django may send uid/token in query parameters or /uid/token/.
    final path = url.pathSegments.where((value) => value.isNotEmpty).toList();
    final uid =
        url.queryParameters['uid'] ??
        (path.length >= 2 ? path[path.length - 2] : null);
    final token =
        url.queryParameters['token'] ?? (path.isNotEmpty ? path.last : null);
    if (uid == null || uid.isEmpty || token == null || token.isEmpty) {
      setState(() => _error = 'تعذر استخراج رمز الاستعادة من الرابط.');
      return;
    }
    setState(() {
      _uid.text = uid;
      _token.text = token;
      _error = null;
    });
  }

  Future<void> _confirmReset() async {
    if (_busy) return;
    if (_uid.text.trim().isEmpty ||
        _token.text.trim().isEmpty ||
        _password.text.isEmpty ||
        _password.text != _confirm.text) {
      setState(() => _error = 'تأكد من UID والرمز وتطابق كلمتي المرور.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      await _auth.confirmPasswordReset(
        uid: _uid.text,
        token: _token.text,
        newPassword: _password.text,
        confirmPassword: _confirm.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تحديث كلمة المرور. سجّل الدخول بكلمتك الجديدة.'),
        ),
      );
      Navigator.of(context).pop();
    } on AuthFailure catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _auth.dispose();
    _email.dispose();
    _link.dispose();
    _uid.dispose();
    _token.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.palladian,
    appBar: AppBar(title: const Text('استعادة كلمة المرور')),
    body: SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: AppColors.softWhite,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.oatmeal),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'استعادة الدخول',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppColors.abyssalBlue,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'أدخل بريدك الإلكتروني لطلب تعليمات الاستعادة.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.blueFantastic),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'البريد الإلكتروني',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _busy ? null : _requestReset,
                    child: const Text('إرسال تعليمات الاستعادة'),
                  ),
                  if (_requested) ...[
                    const SizedBox(height: 28),
                    const Text(
                      'أكمل العملية باستخدام UID والرمز الموجودين في رسالة الاستعادة.',
                      style: TextStyle(color: AppColors.blueFantastic),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _link,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'رابط الاستعادة (اختياري)',
                      ),
                    ),
                    TextButton(
                      onPressed: _readResetLink,
                      child: const Text('قراءة UID والرمز من الرابط'),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _uid,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'UID من رسالة البريد',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _token,
                      textDirection: TextDirection.ltr,
                      decoration: const InputDecoration(
                        labelText: 'رمز إعادة التعيين',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'كلمة المرور الجديدة',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _confirm,
                      obscureText: true,
                      enableSuggestions: false,
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'تأكيد كلمة المرور',
                      ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: _busy ? null : _confirmReset,
                      child: const Text('تغيير كلمة المرور'),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.truffleTrouble),
                    ),
                  ],
                  if (_message != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _message!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.blueFantastic),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
