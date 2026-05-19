import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Centralized design tokens for the voting app.
/// Aesthetic: clean / trust-portal. Deep navy primary, soft slate borders,
/// generous whitespace, restrained color.

class AppColors {
  AppColors._();

  static const Color primary        = Color(0xFF1B3B6F);
  static const Color primaryDark    = Color(0xFF0F2A55);
  static const Color primaryLight   = Color(0xFF2E5C9E);
  static const Color primarySurface = Color(0xFFEAF1FB);

  static const Color background     = Color(0xFFF5F7FB);
  static const Color surface        = Color(0xFFFFFFFF);
  static const Color surfaceMuted   = Color(0xFFF8FAFC);

  static const Color border         = Color(0xFFE2E8F0);
  static const Color borderStrong   = Color(0xFFCBD5E1);

  static const Color textPrimary    = Color(0xFF0B1F38);
  static const Color textBody       = Color(0xFF2D3D54);
  static const Color textMuted      = Color(0xFF6B7B92);
  static const Color textOnPrimary  = Color(0xFFFFFFFF);

  static const Color success        = Color(0xFF15803D);
  static const Color successSurface = Color(0xFFE7F5EC);
  static const Color warning        = Color(0xFFB45309);
  static const Color warningSurface = Color(0xFFFDF1E1);
  static const Color danger         = Color(0xFFB91C1C);
  static const Color dangerSurface  = Color(0xFFFCE7E7);
  static const Color info           = Color(0xFF1D4ED8);
  static const Color infoSurface    = Color(0xFFE3EAFB);
}

class AppSpacing {
  AppSpacing._();
  static const double xs   = 4;
  static const double sm   = 8;
  static const double md   = 12;
  static const double lg   = 16;
  static const double xl   = 24;
  static const double xxl  = 32;
  static const double xxxl = 48;
}

class AppRadius {
  AppRadius._();
  static const double sm  = 8;
  static const double md  = 12;
  static const double lg  = 16;
  static const double xl  = 20;
  static const double pill = 999;
}

class AppShadows {
  AppShadows._();
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x0A0B1F38),
      blurRadius: 12,
      offset: Offset(0, 2),
    ),
  ];
  static const List<BoxShadow> lifted = [
    BoxShadow(
      color: Color(0x140B1F38),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];
}

ThemeData buildAppTheme() {
  final base = ThemeData.light(useMaterial3: true);
  final textTheme = GoogleFonts.interTextTheme(base.textTheme).apply(
    bodyColor: AppColors.textBody,
    displayColor: AppColors.textPrimary,
  );

  return base.copyWith(
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      onPrimary: AppColors.textOnPrimary,
      surface: AppColors.surface,
      onSurface: AppColors.textPrimary,
      error: AppColors.danger,
    ),
    scaffoldBackgroundColor: AppColors.background,
    textTheme: textTheme.copyWith(
      displayLarge:   textTheme.displayLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
      displayMedium:  textTheme.displayMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.5),
      headlineLarge:  textTheme.headlineLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
      headlineMedium: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.3),
      headlineSmall:  textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
      titleLarge:     textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 18),
      titleMedium:    textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600, fontSize: 15),
      titleSmall:     textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600, fontSize: 13),
      bodyLarge:      textTheme.bodyLarge?.copyWith(fontSize: 15, height: 1.45),
      bodyMedium:     textTheme.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
      bodySmall:      textTheme.bodySmall?.copyWith(fontSize: 12.5, color: AppColors.textMuted),
      labelLarge:     textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 17,
        fontWeight: FontWeight.w600,
      ),
      iconTheme: IconThemeData(color: AppColors.textPrimary),
    ),
    cardTheme: CardThemeData(
      color: AppColors.surface,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        side: const BorderSide(color: AppColors.border),
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.border,
      space: 1,
      thickness: 1,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.md,
      ),
      hintStyle: const TextStyle(color: AppColors.textMuted),
      labelStyle: const TextStyle(color: AppColors.textMuted),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.danger),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
      ),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: AppColors.textMuted,
        elevation: 0,
        minimumSize: const Size.fromHeight(50),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.primary,
        side: const BorderSide(color: AppColors.borderStrong),
        minimumSize: const Size.fromHeight(50),
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
        textStyle: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.primary,
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: AppColors.textPrimary,
      contentTextStyle: TextStyle(color: Colors.white),
      behavior: SnackBarBehavior.floating,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.primary,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: AppColors.surfaceMuted,
      side: const BorderSide(color: AppColors.border),
      labelStyle: const TextStyle(
        color: AppColors.textBody,
        fontSize: 12.5,
        fontWeight: FontWeight.w600,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    ),
  );
}
