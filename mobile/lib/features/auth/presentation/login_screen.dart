import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../data/auth_service.dart';
import 'password_reset_screen.dart';
import 'register_screen.dart';
import 'verify_email_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.onAuthenticated, this.onBackToWelcome});

  // Keeps compatibility with the existing AppEntryScreen flow.
  final Future<void> Function(String email)? onAuthenticated;
  final VoidCallback? onBackToWelcome;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _authService = AuthService();

  bool _loading = false;
  bool _showPassword = false;
  String? _error;

  Future<void> _login() async {
    if (_loading) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final email = await _authService.login(
        email: _emailController.text,
        password: _passwordController.text,
      );

      if (!mounted) return;
      if (widget.onAuthenticated != null) {
        await widget.onAuthenticated!(email);
      } else {
        Navigator.of(context).pop(email);
      }
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'تعذر إتمام تسجيل الدخول. حاول مرة أخرى.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openRegister() async {
    if (_loading) return;

    // Null: registration cancelled. False: created, awaiting verification.
    // True: registration followed by successful email verification.
    final result = await Navigator.of(context).push<Object?>(
      MaterialPageRoute<Object?>(builder: (_) => const RegisterScreen()),
    );
    if (!mounted || result == null) return;

    // Google sign-in was completed on the registration screen. The nested
    // registration route has been popped, so app navigation remains correct.
    if (result is String) {
      if (widget.onAuthenticated != null) {
        await widget.onAuthenticated!(result);
      } else {
        Navigator.of(context).pop(result);
      }
      return;
    }
    if (result is! bool) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            result
                ? 'تم تأكيد البريد بنجاح. يمكنك الآن تسجيل الدخول.'
                : 'تم إنشاء الحساب. أكّد بريدك قبل تسجيل الدخول.',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
  }

  Future<void> _openVerification() async {
    if (_loading) return;
    final verified = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => VerifyEmailScreen(email: _emailController.text.trim()),
      ),
    );
    if (!mounted || verified != true) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('تم تأكيد البريد بنجاح. سجّل الدخول الآن.'),
          duration: Duration(seconds: 4),
        ),
      );
  }

  Future<void> _openPasswordReset() async {
    if (_loading) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const PasswordResetScreen()),
    );
  }

  void _goBack() {
    if (_loading) return;
    if (widget.onBackToWelcome != null) {
      widget.onBackToWelcome!();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _authService.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final canGoBack =
        widget.onBackToWelcome != null || Navigator.of(context).canPop();

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.palladian,
        body: SafeArea(
          child: Column(
            children: [
              if (canGoBack)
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
                        onPressed: _loading ? null : _goBack,
                        tooltip: 'رجوع',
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
                    padding: const EdgeInsets.fromLTRB(22, 28, 22, 34),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: reduceMotion ? 1 : 0,
                          end: 1,
                        ),
                        duration: reduceMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 420),
                        curve: Curves.easeOutCubic,
                        builder: (context, progress, child) {
                          return Opacity(
                            opacity: progress,
                            child: Transform.translate(
                              offset: Offset(0, 12 * (1 - progress)),
                              child: child,
                            ),
                          );
                        },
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
                            SizedBox(
                              height: MediaQuery.sizeOf(context).height < 720
                                  ? 116
                                  : 152,
                              width: double.infinity,
                              child: Image.asset(
                                'assets/images/login_hero.webp',
                                fit: BoxFit.contain,
                                excludeFromSemantics: true,
                              ),
                            ),
                            const SizedBox(height: 12),
                            const Text(
                              'أهلًا بعودتك',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 31,
                                fontWeight: FontWeight.w800,
                                color: AppColors.abyssalBlue,
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Text(
                              'سجّل الدخول لمتابعة خدماتك',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 15,
                                height: 1.5,
                                color: AppColors.blueFantastic,
                              ),
                            ),
                            const SizedBox(height: 30),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(22),
                              decoration: BoxDecoration(
                                color: AppColors.softWhite,
                                borderRadius: BorderRadius.circular(24),
                                border: Border.all(color: AppColors.oatmeal),
                              ),
                              child: AutofillGroup(
                                child: Form(
                                  key: _formKey,
                                  autovalidateMode:
                                      AutovalidateMode.onUserInteraction,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      const _FieldLabel('البريد الإلكتروني'),
                                      const SizedBox(height: 10),
                                      TextFormField(
                                        controller: _emailController,
                                        textDirection: TextDirection.ltr,
                                        textAlign: TextAlign.left,
                                        keyboardType:
                                            TextInputType.emailAddress,
                                        textInputAction: TextInputAction.next,
                                        autofillHints: const [
                                          AutofillHints.email,
                                        ],
                                        decoration: _inputDecoration(
                                          hint: 'name@example.com',
                                        ),
                                        validator: (value) {
                                          final email = value?.trim() ?? '';
                                          if (email.isEmpty) {
                                            return 'أدخل البريد الإلكتروني';
                                          }
                                          if (!RegExp(
                                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                          ).hasMatch(email)) {
                                            return 'البريد الإلكتروني غير صحيح';
                                          }
                                          return null;
                                        },
                                      ),
                                      const SizedBox(height: 20),
                                      const _FieldLabel('كلمة المرور'),
                                      const SizedBox(height: 10),
                                      TextFormField(
                                        controller: _passwordController,
                                        obscureText: !_showPassword,
                                        enableSuggestions: false,
                                        autocorrect: false,
                                        textDirection: TextDirection.ltr,
                                        textAlign: TextAlign.left,
                                        textInputAction: TextInputAction.done,
                                        autofillHints: const [
                                          AutofillHints.password,
                                        ],
                                        decoration: _inputDecoration(
                                          hint: 'كلمة المرور',
                                          suffix: TextButton(
                                            onPressed: () => setState(() {
                                              _showPassword = !_showPassword;
                                            }),
                                            child: Text(
                                              _showPassword ? 'إخفاء' : 'إظهار',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.blueFantastic,
                                              ),
                                            ),
                                          ),
                                        ),
                                        validator: (value) {
                                          if (value == null || value.isEmpty) {
                                            return 'أدخل كلمة المرور';
                                          }
                                          return null;
                                        },
                                        onFieldSubmitted: (_) => _login(),
                                      ),
                                      Align(
                                        alignment:
                                            AlignmentDirectional.centerStart,
                                        child: TextButton(
                                          onPressed: _loading
                                              ? null
                                              : _openPasswordReset,
                                          child: const Text(
                                            'نسيت كلمة المرور؟',
                                          ),
                                        ),
                                      ),
                                      if (_error != null) ...[
                                        const SizedBox(height: 16),
                                        Semantics(
                                          liveRegion: true,
                                          child: Text(
                                            _error!,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.truffleTrouble,
                                            ),
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 26),
                                      SizedBox(
                                        width: double.infinity,
                                        height: 54,
                                        child: FilledButton(
                                          onPressed: _loading ? null : _login,
                                          style: FilledButton.styleFrom(
                                            backgroundColor:
                                                AppColors.blueFantastic,
                                            foregroundColor:
                                                AppColors.softWhite,
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                            elevation: 0,
                                          ),
                                          child: _loading
                                              ? const SizedBox(
                                                  width: 22,
                                                  height: 22,
                                                  child:
                                                      CircularProgressIndicator(
                                                        strokeWidth: 2,
                                                        color:
                                                            AppColors.softWhite,
                                                      ),
                                                )
                                              : const Text(
                                                  'تسجيل الدخول',
                                                  style: TextStyle(
                                                    fontSize: 16,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                        ),
                                      ),
                                      const SizedBox(height: 22),
                                      const Text(
                                        'ليس لديك حساب؟',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 14,
                                          color: AppColors.blueFantastic,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      SizedBox(
                                        width: double.infinity,
                                        height: 52,
                                        child: OutlinedButton(
                                          onPressed: _loading
                                              ? null
                                              : _openRegister,
                                          style: OutlinedButton.styleFrom(
                                            backgroundColor:
                                                AppColors.softWhite,
                                            foregroundColor:
                                                AppColors.truffleTrouble,
                                            side: const BorderSide(
                                              color: AppColors.truffleTrouble,
                                              width: 1.2,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(16),
                                            ),
                                          ),
                                          child: const Text(
                                            'إنشاء حساب جديد',
                                            style: TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      TextButton(
                                        onPressed: _loading
                                            ? null
                                            : _openVerification,
                                        child: const Text(
                                          'لديك حساب غير مؤكد؟ تأكيد البريد',
                                          textAlign: TextAlign.center,
                                          style: TextStyle(
                                            color: AppColors.blueFantastic,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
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

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Text(
      label,
      style: const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: AppColors.abyssalBlue,
      ),
    );
  }
}

InputDecoration _inputDecoration({required String hint, Widget? suffix}) {
  final outline = OutlineInputBorder(
    borderRadius: BorderRadius.circular(15),
    borderSide: const BorderSide(color: AppColors.oatmeal),
  );
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(color: AppColors.blueFantastic),
    filled: true,
    fillColor: AppColors.softWhite,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    border: outline,
    enabledBorder: outline,
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: AppColors.blueFantastic, width: 1.6),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: AppColors.truffleTrouble),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(15),
      borderSide: const BorderSide(color: AppColors.truffleTrouble, width: 1.6),
    ),
    suffixIcon: suffix,
    suffixIconConstraints: const BoxConstraints(minWidth: 58, minHeight: 40),
  );
}
