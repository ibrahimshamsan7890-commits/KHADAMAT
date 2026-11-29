import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/theme/app_colors.dart';
import '../data/auth_service.dart';

/// Confirms email using a six-digit one-time code received by email.
class VerifyEmailScreen extends StatefulWidget {
  const VerifyEmailScreen({super.key, required this.email});

  final String email;

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  final AuthService _auth = AuthService();
  final TextEditingController _tokenController = TextEditingController();
  late final TextEditingController _emailController = TextEditingController(
    text: widget.email,
  );

  bool _verifying = false;
  bool _resending = false;
  String? _error;
  String? _info;

  bool get _busy => _verifying || _resending;

  Future<void> _verify() async {
    if (_busy) return;
    if (!RegExp(r'^\d{6}$').hasMatch(_tokenController.text.trim())) {
      setState(() {
        _error = 'أدخل رمز التأكيد المكوّن من 6 أرقام.';
        _info = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _verifying = true;
      _error = null;
      _info = null;
    });
    try {
      await _auth.verifyEmail(
        email: _emailController.text.trim(),
        code: _tokenController.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'تعذر تأكيد البريد. أعد المحاولة.');
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  Future<void> _resend() async {
    if (_busy) return;
    final email = _emailController.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      setState(() {
        _error = 'أدخل بريدًا إلكترونيًا صحيحًا لإعادة الإرسال.';
        _info = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _resending = true;
      _error = null;
      _info = null;
    });
    try {
      await _auth.resendEmailVerification(email);
      if (!mounted) return;
      // Deliberately generic: the API must not reveal account existence.
      setState(() {
        _info = 'إذا كان الحساب بانتظار التأكيد، فسيُرسل رمز جديد.';
      });
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذر إعادة الإرسال. حاول مجددًا.');
    } finally {
      if (mounted) setState(() => _resending = false);
    }
  }

  @override
  void dispose() {
    _auth.dispose();
    _tokenController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration(String hint) => InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: AppColors.softWhite,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: AppColors.oatmeal),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: AppColors.blueFantastic, width: 1.5),
    ),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
  );

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.palladian,
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.softWhite,
                      border: Border.all(color: AppColors.oatmeal),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: IconButton(
                      tooltip: 'رجوع',
                      onPressed: _busy
                          ? null
                          : () => Navigator.of(context).pop(false),
                      icon: const Icon(
                        Icons.arrow_forward_rounded,
                        color: AppColors.blueFantastic,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 32),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        children: [
                          Container(
                            width: 46,
                            height: 5,
                            decoration: BoxDecoration(
                              color: AppColors.gold,
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          const SizedBox(height: 20),
                          const Text(
                            'تأكيد البريد الإلكتروني',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w800,
                              color: AppColors.abyssalBlue,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'أدخل الرمز المكوّن من 6 أرقام الذي وصل إلى بريدك الإلكتروني. صلاحيته 10 دقائق.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.blueFantastic,
                              fontSize: 14,
                              height: 1.6,
                            ),
                          ),
                          const SizedBox(height: 26),
                          Container(
                            width: double.infinity,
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
                                  'البريد الإلكتروني',
                                  style: TextStyle(
                                    color: AppColors.abyssalBlue,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                TextFormField(
                                  controller: _emailController,
                                  enabled: !_busy,
                                  keyboardType: TextInputType.emailAddress,
                                  textDirection: TextDirection.ltr,
                                  textAlign: TextAlign.left,
                                  decoration: _fieldDecoration(
                                    'name@example.com',
                                  ),
                                ),
                                const SizedBox(height: 20),
                                const Text(
                                  'رمز التأكيد (6 أرقام)',
                                  style: TextStyle(
                                    color: AppColors.abyssalBlue,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 9),
                                TextFormField(
                                  controller: _tokenController,
                                  enabled: !_busy,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: [
                                    FilteringTextInputFormatter.digitsOnly,
                                    LengthLimitingTextInputFormatter(6),
                                  ],
                                  maxLength: 6,
                                  maxLines: 1,
                                  enableSuggestions: false,
                                  autocorrect: false,
                                  textDirection: TextDirection.ltr,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 6,
                                    color: AppColors.abyssalBlue,
                                  ),
                                  decoration: _fieldDecoration('000000'),
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: 8),
                                  Semantics(
                                    liveRegion: true,
                                    child: Text(
                                      _error!,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        color: AppColors.truffleTrouble,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                                if (_info != null) ...[
                                  const SizedBox(height: 8),
                                  Text(
                                    _info!,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      color: AppColors.blueFantastic,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 22),
                                SizedBox(
                                  height: 54,
                                  child: FilledButton(
                                    onPressed: _busy ? null : _verify,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.blueFantastic,
                                      foregroundColor: AppColors.softWhite,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                    ),
                                    child: _verifying
                                        ? const SizedBox(
                                            height: 22,
                                            width: 22,
                                            child: CircularProgressIndicator(
                                              color: AppColors.softWhite,
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Text(
                                            'تأكيد البريد',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextButton(
                                  onPressed: _busy ? null : _resend,
                                  child: Text(
                                    _resending
                                        ? 'جارٍ طلب رسالة جديدة...'
                                        : 'إعادة إرسال رمز التأكيد',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
