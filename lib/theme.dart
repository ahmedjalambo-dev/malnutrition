import 'package:flutter/material.dart';

/// Design tokens. One place for colour, spacing, radius and type.
abstract final class AppColors {
  static const primary = Color(0xFF0F5F5C);
  static const primaryTint = Color(0xFFE4F0EF);
  static const background = Color(0xFFF6F7F7);
  static const surface = Color(0xFFFFFFFF);
  static const border = Color(0xFFE1E4E4);
  static const borderStrong = Color(0xFFC9CFCF);
  static const text = Color(0xFF1B2424);
  static const textMuted = Color(0xFF5B6666);
  static const neutralTint = Color(0xFFEEF1F1);

  // Status colours (foreground on tint background, AA contrast).
  static const sam = Color(0xFFB3261E);
  static const samTint = Color(0xFFFDECEA);
  static const mam = Color(0xFFA35200);
  static const mamTint = Color(0xFFFFF3E0);
  static const normal = Color(0xFF1E7A3C);
  static const normalTint = Color(0xFFE8F5EC);
  static const na = Color(0xFF5B6666);
  static const naTint = Color(0xFFEEF1F1);
}

abstract final class Space {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 24.0;
  static const xxl = 32.0;
}

abstract final class Radii {
  static const field = 12.0;
  static const card = 16.0;
  static const hero = 20.0;
}

// Inter comes first in both languages: it has no Arabic letters, so those
// always come from Vazirmatn, while digits and Latin always come from Inter
// and a measurement looks the same in Arabic and English.
const _font = 'Inter';
const _fontFallback = ['Vazirmatn'];

/// Equal-width digits, so a number does not shift while it is typed. Only for
/// number fields: in Inter this also widens the hyphen ("z - score").
const tabularDigits = [FontFeature.tabularFigures()];

// letterSpacing 0: Material's default spacing is tuned for Roboto and is too
// loose for Inter.
TextTheme _textTheme() => const TextTheme(
      headlineSmall: TextStyle(
          fontSize: 24, fontWeight: FontWeight.w700, height: 1.3, color: AppColors.text,
          letterSpacing: 0),
      titleLarge: TextStyle(
          fontSize: 19, fontWeight: FontWeight.w600, height: 1.3, color: AppColors.text,
          letterSpacing: 0),
      titleMedium: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w600, height: 1.4, color: AppColors.text,
          letterSpacing: 0),
      titleSmall: TextStyle(
          fontSize: 14, fontWeight: FontWeight.w600, height: 1.4, color: AppColors.textMuted,
          letterSpacing: 0),
      bodyLarge: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w400, height: 1.5, color: AppColors.text,
          letterSpacing: 0),
      bodyMedium: TextStyle(
          fontSize: 15, fontWeight: FontWeight.w400, height: 1.5, color: AppColors.text,
          letterSpacing: 0),
      bodySmall: TextStyle(
          fontSize: 13, fontWeight: FontWeight.w400, height: 1.5, color: AppColors.textMuted,
          letterSpacing: 0),
      labelLarge: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w600, height: 1.3,
          letterSpacing: 0),
      labelMedium: TextStyle(
          fontSize: 15, fontWeight: FontWeight.w500, height: 1.4, color: AppColors.text,
          letterSpacing: 0),
      labelSmall: TextStyle(
          fontSize: 12, fontWeight: FontWeight.w600, height: 1.3,
          letterSpacing: 0),
    );

ThemeData buildTheme() {
  final fieldShape = OutlineInputBorder(
    borderRadius: BorderRadius.circular(Radii.field),
    borderSide: const BorderSide(color: AppColors.borderStrong),
  );
  // Button text styles replace the theme's text style entirely, so they
  // must name the font themselves.
  TextStyle btn(double size) => TextStyle(
      fontFamily: _font,
      fontFamilyFallback: _fontFallback,
      fontSize: size,
      fontWeight: FontWeight.w600,
      letterSpacing: 0);
  final buttonShape =
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

  return ThemeData(
    useMaterial3: true,
    fontFamily: _font,
    fontFamilyFallback: _fontFallback,
    colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary).copyWith(
      primary: AppColors.primary,
      onPrimary: Colors.white,
      primaryContainer: AppColors.primaryTint,
      surface: AppColors.surface,
      onSurface: AppColors.text,
      onSurfaceVariant: AppColors.textMuted,
      outline: AppColors.borderStrong,
      outlineVariant: AppColors.border,
      error: AppColors.sam,
    ),
    scaffoldBackgroundColor: AppColors.background,
    textTheme: _textTheme(),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.text,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      toolbarHeight: 64,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: Space.lg, vertical: 14),
      border: fieldShape,
      enabledBorder: fieldShape,
      focusedBorder: fieldShape.copyWith(
          borderSide: const BorderSide(color: AppColors.primary, width: 2)),
      errorBorder: fieldShape.copyWith(
          borderSide: const BorderSide(color: AppColors.sam, width: 1.5)),
      focusedErrorBorder: fieldShape.copyWith(
          borderSide: const BorderSide(color: AppColors.sam, width: 2)),
      hintStyle: const TextStyle(color: Color(0xFF9AA3A3), fontWeight: FontWeight.w400),
      suffixStyle: const TextStyle(
          color: AppColors.textMuted, fontSize: 15, fontWeight: FontWeight.w500),
      errorStyle: const TextStyle(color: AppColors.sam, fontSize: 13, height: 1.4),
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 56),
        shape: buttonShape,
        textStyle: btn(17),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(56, 56),
        shape: buttonShape,
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.borderStrong),
        textStyle: btn(16),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        foregroundColor: AppColors.primary,
        textStyle: btn(15),
      ),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.card),
        side: const BorderSide(color: AppColors.border),
      ),
    ),
    dividerTheme: const DividerThemeData(
        color: AppColors.border, thickness: 1, space: 1),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.hero)),
    ),
    snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? Colors.white : AppColors.textMuted),
      trackColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.primary : AppColors.neutralTint),
      trackOutlineColor: WidgetStateProperty.resolveWith((s) =>
          s.contains(WidgetState.selected) ? AppColors.primary : AppColors.borderStrong),
    ),
  );
}
