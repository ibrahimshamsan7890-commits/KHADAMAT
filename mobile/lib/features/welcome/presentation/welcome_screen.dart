import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

/// First-use introduction. The parent owns navigation and session state.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key, required this.onStart});

  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Scaffold(
      backgroundColor: AppColors.softWhite,
      body: Stack(
        children: [
          // All accents are solid flat colors, not gradients or images.
          const Positioned(
            top: 0,
            left: 0,
            child: IgnorePointer(child: _TopAccent()),
          ),
          const Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(child: _BottomAccent()),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxHeight < 660;
                final logoSize = math.min(
                  compact ? 174.0 : 228.0,
                  constraints.maxWidth * 0.62,
                );

                return SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        28,
                        compact ? 36 : 56,
                        28,
                        compact ? 102 : 130,
                      ),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: TweenAnimationBuilder<double>(
                            tween: Tween<double>(
                              begin: reduceMotion ? 1 : 0,
                              end: 1,
                            ),
                            duration: reduceMotion
                                ? Duration.zero
                                : const Duration(milliseconds: 650),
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
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Image.asset(
                                  'assets/images/khadamat_logo.png',
                                  width: logoSize,
                                  height: logoSize,
                                  fit: BoxFit.contain,
                                  semanticLabel: 'الشعار الرسمي لتطبيق خدمات',
                                ),
                                SizedBox(height: compact ? 10 : 18),
                                const Text(
                                  'خدمات',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 42,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.abyssalBlue,
                                  ),
                                ),
                                SizedBox(height: compact ? 28 : 38),
                                const Text(
                                  'كل خدماتك في مكان واحد',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 24,
                                    height: 1.4,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.blueFantastic,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'بسهولة وثقة',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 21,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.truffleTrouble,
                                  ),
                                ),
                                SizedBox(height: compact ? 38 : 60),
                                SizedBox(
                                  width: double.infinity,
                                  height: 60,
                                  child: FilledButton(
                                    onPressed: onStart,
                                    style: FilledButton.styleFrom(
                                      backgroundColor: AppColors.burningFlame,
                                      foregroundColor: AppColors.abyssalBlue,
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(30),
                                      ),
                                    ),
                                    child: const Text(
                                      'ابدأ الآن',
                                      style: TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w800,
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
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Solid-color corner accent (no gradients, no icons).
class _TopAccent extends StatelessWidget {
  const _TopAccent();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 156,
      height: 122,
      child: Stack(
        children: [
          ClipPath(
            clipper: const _CornerCut(),
            child: const ColoredBox(
              color: AppColors.blueFantastic,
              child: SizedBox.expand(),
            ),
          ),
          Positioned(
            left: 72,
            top: 0,
            child: Container(
              width: 52,
              height: 22,
              decoration: const BoxDecoration(
                color: AppColors.champagne,
                borderRadius: BorderRadius.only(
                  bottomRight: Radius.circular(22),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CornerCut extends CustomClipper<Path> {
  const _CornerCut();

  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width * 0.62, size.height * 0.55)
      ..quadraticBezierTo(45, size.height, 0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _BottomAccent extends StatelessWidget {
  const _BottomAccent();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 95,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipPath(
              clipper: const _BottomLeftCut(),
              child: const ColoredBox(color: AppColors.oatmeal),
            ),
          ),
          Positioned.fill(
            child: ClipPath(
              clipper: const _BottomRightCut(),
              child: const ColoredBox(color: AppColors.truffleTrouble),
            ),
          ),
          Positioned.fill(
            child: ClipPath(
              clipper: const _BottomCenterCut(),
              child: const ColoredBox(color: AppColors.blueFantastic),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomLeftCut extends CustomClipper<Path> {
  const _BottomLeftCut();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(0, 22)
    ..quadraticBezierTo(size.width * 0.21, 45, size.width * 0.48, size.height)
    ..lineTo(0, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _BottomRightCut extends CustomClipper<Path> {
  const _BottomRightCut();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width * 0.75, size.height)
    ..quadraticBezierTo(size.width * 0.87, 34, size.width, 15)
    ..lineTo(size.width, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _BottomCenterCut extends CustomClipper<Path> {
  const _BottomCenterCut();

  @override
  Path getClip(Size size) => Path()
    ..moveTo(size.width * 0.29, size.height)
    ..quadraticBezierTo(size.width * 0.68, 22, size.width, 65)
    ..lineTo(size.width, size.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
