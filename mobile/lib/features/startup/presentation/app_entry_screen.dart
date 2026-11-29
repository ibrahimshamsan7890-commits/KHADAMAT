import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../customer/presentation/customer_shell.dart';
import '../../auth/data/auth_service.dart';
import '../../auth/presentation/login_screen.dart';
import '../../welcome/presentation/welcome_screen.dart';

enum _EntryState { loading, welcome, login, account, error }

/// The sole first screen of the app. It validates stored JWT credentials and
/// remembers first-use completion independently of the current access token.
class AppEntryScreen extends StatefulWidget {
  const AppEntryScreen({super.key});

  @override
  State<AppEntryScreen> createState() => _AppEntryScreenState();
}

class _AppEntryScreenState extends State<AppEntryScreen> {
  final AuthService _auth = AuthService();
  _EntryState _state = _EntryState.welcome;
  String? _email;
  String? _errorMessage;
  bool _seenIntroduction = false;

  Future<void> _bootstrap() async {
    setState(() {
      _state = _EntryState.loading;
      _errorMessage = null;
    });

    try {
      final seen = await _auth.hasCompletedIntroduction();
      final email = await _auth.restoreSession();
      if (!mounted) return;
      setState(() {
        _seenIntroduction = seen;
        _email = email;
        _state = email != null
            ? _EntryState.account
            : seen
            ? _EntryState.login
            : _EntryState.welcome;
      });
    } on AuthFailure catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = error.message;
        _state = _EntryState.error;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'تعذر التحقق من الجلسة المحفوظة.';
        _state = _EntryState.error;
      });
    }
  }

  Future<void> _openLogin() async {
    // Reuse the existing session restoration code without changing it.
    await _bootstrap();
    if (!mounted) return;
    // On first launch _bootstrap may route to welcome when there is no
    // saved session. Continue to login instead of reopening this page.
    if (_state == _EntryState.welcome) {
      setState(() => _state = _EntryState.login);
    }
  }

  Future<void> _authenticated(String email) async {
    // A completed login is what makes the welcome page disappear forever,
    // until the app data itself is cleared/reinstalled.
    try {
      await _auth.markIntroductionCompleted();
    } catch (_) {
      // Valid JWT tokens remain stored. At next launch session restore
      // still enters the account directly.
    }
    if (!mounted) return;
    setState(() {
      _email = email;
      _seenIntroduction = true;
      _state = _EntryState.account;
    });
  }

  Future<void> _logout() async {
    await _auth.logout();
    if (!mounted) return;
    setState(() {
      _email = null;
      _state = _EntryState.login;
    });
  }

  @override
  void dispose() {
    _auth.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    switch (_state) {
      case _EntryState.loading:
        return const Scaffold(
          backgroundColor: AppColors.softWhite,
          body: Center(
            child: CircularProgressIndicator(color: AppColors.blueFantastic),
          ),
        );

      case _EntryState.welcome:
        return WelcomeScreen(onStart: _openLogin);

      case _EntryState.login:
        return LoginScreen(
          onAuthenticated: _authenticated,
          onBackToWelcome: _seenIntroduction
              ? null
              : () => setState(() => _state = _EntryState.welcome),
        );

      case _EntryState.account:
        return CustomerShell(email: _email!, onLogout: _logout);

      case _EntryState.error:
        return Scaffold(
          backgroundColor: AppColors.softWhite,
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'تعذر استعادة الجلسة',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                        color: AppColors.abyssalBlue,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _errorMessage ?? 'حدث خطأ في الاتصال.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.truffleTrouble),
                    ),
                    const SizedBox(height: 25),
                    FilledButton(
                      onPressed: _bootstrap,
                      child: const Text('إعادة المحاولة'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
    }
  }
}
