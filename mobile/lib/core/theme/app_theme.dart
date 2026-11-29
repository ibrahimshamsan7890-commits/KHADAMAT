import 'package:flutter/material.dart';

import 'app_colors.dart';

abstract final class AppTheme {
  static ThemeData get light => ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,

    colorScheme: const ColorScheme.light(
      primary: AppColors.blueFantastic,
      onPrimary: AppColors.softWhite,
      primaryContainer: AppColors.palladian,
      onPrimaryContainer: AppColors.abyssalBlue,
      secondary: AppColors.gold,
      onSecondary: AppColors.abyssalBlue,
      secondaryContainer: AppColors.champagne,
      onSecondaryContainer: AppColors.abyssalBlue,
      surface: AppColors.softWhite,
      onSurface: AppColors.abyssalBlue,
      error: AppColors.truffleTrouble,
      onError: AppColors.softWhite,
      outline: AppColors.oatmeal,
      outlineVariant: AppColors.oatmeal,
    ),

    scaffoldBackgroundColor: AppColors.palladian,

    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.palladian,
      foregroundColor: AppColors.abyssalBlue,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
    ),

    textTheme: const TextTheme(
      headlineSmall: TextStyle(
        fontSize: 27,
        fontWeight: FontWeight.w700,
        color: AppColors.abyssalBlue,
      ),
      titleLarge: TextStyle(
        fontSize: 21,
        fontWeight: FontWeight.w700,
        color: AppColors.abyssalBlue,
      ),
      bodyMedium: TextStyle(
        fontSize: 15,
        color: AppColors.abyssalBlue,
        height: 1.6,
      ),
    ),

    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.blueFantastic,
        foregroundColor: AppColors.softWhite,
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),

    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.blueFantastic,
        minimumSize: const Size(0, 52),
        side: const BorderSide(color: AppColors.oatmeal),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    ),

    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.softWhite,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.oatmeal),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.oatmeal),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(
          color: AppColors.blueFantastic,
          width: 1.8,
        ),
      ),
    ),
  );
}
