import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const Color bgPrimary = Color(0xFF0F172A);
  static const Color bgSurface = Color(0xFF111827);
  static const Color bgCard = Color(0xFF1F2937);
  static const Color border = Color(0xFF374151);

  static const Color accentBlue = Color(0xFF2563EB);
  static const Color radarAmber = Color(0xFFD97706);
  static const Color semaforoRed = Color(0xFFDC2626);
  static const Color mixtaViolet = Color(0xFF7C3AED);
  static const Color sendaCyan = Color(0xFF0284C7);
  static const Color carrilTeal = Color(0xFF0D9488);
  static const Color otherSlate = Color(0xFF64748B);
  static const Color successGreen = Color(0xFF16A34A);
}

class AppTheme {
  AppTheme._();

  static ThemeData get darkTheme {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: AppColors.bgPrimary,
      colorScheme: const ColorScheme.dark(
        primary: AppColors.accentBlue,
        secondary: AppColors.radarAmber,
        surface: AppColors.bgSurface,
        error: AppColors.semaforoRed,
      ),
      cardTheme: CardThemeData(
        color: AppColors.bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.bgCard,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.accentBlue, width: 1.5),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.bgSurface,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
    );
  }
}
