import 'package:flutter/material.dart';

class AppColors {
  static const bg = Color(0xFF080D18);
  static const surface = Color(0xFF101728);
  static const surfaceHigh = Color(0xFF182034);
  static const violet = Color(0xFF7C3AED);
  static const cyan = Color(0xFF22D3EE);
  static const teal = Color(0xFF2DD4BF);
  static const amber = Color(0xFFF59E0B);
  static const red = Color(0xFFEF4444);
  static const green = Color(0xFF34D399);
  static const textPrimary = Color(0xFFF1F5F9);
  static const textSecondary = Color(0xFF93A1B8);
  static const border = Color(0xFF1E2942);
}

ThemeData buildTheme() {
  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.violet,
    brightness: Brightness.dark,
  ).copyWith(
    primary: AppColors.violet,
    secondary: AppColors.cyan,
    surface: AppColors.surface,
    error: AppColors.red,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    fontFamily: 'Almarai',
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.bg,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.bg,
      elevation: 0,
      centerTitle: false,
      foregroundColor: AppColors.textPrimary,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.surfaceHigh,
      contentTextStyle: TextStyle(fontFamily: 'Almarai', color: AppColors.textPrimary),
      behavior: SnackBarBehavior.floating,
    ),
    dividerColor: AppColors.border,
  );
}

const TextStyle kH1 = TextStyle(fontFamily: 'Almarai', fontSize: 26, fontWeight: FontWeight.w800, color: AppColors.textPrimary, height: 1.4);
const TextStyle kH2 = TextStyle(fontFamily: 'Almarai', fontSize: 19, fontWeight: FontWeight.w700, color: AppColors.textPrimary, height: 1.4);
const TextStyle kBody = TextStyle(fontFamily: 'Almarai', fontSize: 14, color: AppColors.textPrimary, height: 1.6);
const TextStyle kMuted = TextStyle(fontFamily: 'Almarai', fontSize: 13, color: AppColors.textSecondary, height: 1.5);
const TextStyle kNumber = TextStyle(fontFamily: 'Almarai', fontSize: 34, fontWeight: FontWeight.w800, color: AppColors.textPrimary);
