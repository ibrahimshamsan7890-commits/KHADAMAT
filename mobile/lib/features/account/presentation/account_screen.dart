import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// Minimal authenticated account area. The full customer dashboard is next.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.email, required this.onLogout});

  final String email;
  final Future<void> Function() onLogout;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  bool _loggingOut = false;

  Future<void> _logout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      await widget.onLogout();
    } finally {
      if (mounted) setState(() => _loggingOut = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.softWhite,
      appBar: AppBar(
        title: const Text('حسابي'),
        centerTitle: true,
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'مرحبًا بك في خدمات',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.abyssalBlue,
                      fontSize: 27,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'تم تسجيل الدخول إلى حسابك بنجاح',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.truffleTrouble,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 30),
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: AppColors.palladian,
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'البريد الإلكتروني',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.abyssalBlue,
                          ),
                        ),
                        const SizedBox(height: 10),
                        SelectableText(
                          widget.email,
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                            color: AppColors.blueFantastic,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 54,
                    child: OutlinedButton(
                      onPressed: _loggingOut ? null : _logout,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.abyssalBlue,
                        side: const BorderSide(color: AppColors.truffleTrouble),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                      ),
                      child: Text(
                        _loggingOut ? 'جارٍ تسجيل الخروج...' : 'تسجيل الخروج',
                      ),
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
