import 'package:flutter/material.dart';

/// Official KHADAMAT color palette.
///
/// Solid colors only.
/// No gradients or decorative color waves.
abstract final class AppColors {
  static const Color palladian = Color(0xFFEEE9DF);
  static const Color oatmeal = Color(0xFFC9C1B1);

  static const Color blueFantastic = Color(0xFF2C3B4D);
  static const Color burningFlame = Color(0xFFFFB162);
  static const Color truffleTrouble = Color(0xFFA35139);
  static const Color abyssalBlue = Color(0xFF1B2632);

  static const Color softWhite = Color(0xFFFFFCF7);
  static const Color champagne = Color(0xFFE8C88A);
  static const Color gold = Color(0xFFD99A3D);

  // Semantic colors
  static const Color primary = blueFantastic;
  static const Color background = palladian;
  static const Color surface = softWhite;
  static const Color textPrimary = abyssalBlue;
  static const Color textSecondary = blueFantastic;
  static const Color border = oatmeal;
  static const Color accent = gold;
}
