import 'package:flutter/material.dart';

/// Paleta oficial e identidad visual de Kosmos WMS (móvil operario).
abstract final class KosmosColors {
  static const Color headerDark = Color(0xFF1E2832);
  static const Color primaryBlue = Color(0xFF1D49D8);
  static const Color background = Color(0xFFF1F2F4);
  static const Color cardSurface = Color(0xFFFFFFFF);
  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color border = Color(0xFFCED3DB);

  static const Color success = Color(0xFF15803D);
  static const Color successBg = Color(0xFFDCFCE7);
  static const Color error = Color(0xFFB91C1C);
  static const Color errorBg = Color(0xFFFEF2F2);
  static const Color warning = Color(0xFF9A3412);
  static const Color warningBg = Color(0xFFFFF7ED);
  static const Color disabled = Color(0xFF9CA3AF);

  static const Color infoBg = Color(0xFFEFF6FF);
  static const Color infoText = Color(0xFF1E40AF);
}

abstract final class KosmosTypography {
  static const String monospaceFamily = 'monospace';

  static TextStyle mono({
    double fontSize = 15,
    FontWeight fontWeight = FontWeight.w600,
    Color color = KosmosColors.textPrimary,
  }) {
    return TextStyle(
      fontFamily: monospaceFamily,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: 0.3,
    );
  }
}

abstract final class KosmosTheme {
  static ThemeData build() {
    const colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: KosmosColors.primaryBlue,
      onPrimary: Colors.white,
      secondary: KosmosColors.headerDark,
      onSecondary: Colors.white,
      error: KosmosColors.error,
      onError: Colors.white,
      surface: KosmosColors.cardSurface,
      onSurface: KosmosColors.textPrimary,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: KosmosColors.background,
      appBarTheme: const AppBarTheme(
        backgroundColor: KosmosColors.headerDark,
        foregroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: Colors.white,
          fontSize: 19,
          fontWeight: FontWeight.w700,
        ),
      ),
      textTheme: const TextTheme(
        headlineSmall: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: KosmosColors.textPrimary,
        ),
        titleLarge: TextStyle(
          fontSize: 19,
          fontWeight: FontWeight.w700,
          color: KosmosColors.textPrimary,
        ),
        titleMedium: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.w600,
          color: KosmosColors.textPrimary,
        ),
        bodyLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: KosmosColors.textPrimary,
        ),
        bodyMedium: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w400,
          color: KosmosColors.textSecondary,
        ),
        bodySmall: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w400,
          color: KosmosColors.textSecondary,
        ),
        labelLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: KosmosColors.textPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: KosmosColors.cardSurface,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: KosmosColors.border),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        labelStyle: const TextStyle(
          fontSize: 16,
          color: KosmosColors.textSecondary,
        ),
        hintStyle: const TextStyle(
          fontSize: 16,
          color: KosmosColors.disabled,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: KosmosColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: KosmosColors.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: KosmosColors.primaryBlue, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: KosmosColors.error, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: KosmosColors.error, width: 2),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(88, 56),
          backgroundColor: KosmosColors.primaryBlue,
          foregroundColor: Colors.white,
          disabledBackgroundColor: KosmosColors.disabled,
          disabledForegroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(88, 56),
          foregroundColor: KosmosColors.primaryBlue,
          backgroundColor: Colors.white,
          side: const BorderSide(color: KosmosColors.border, width: 1.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: KosmosColors.border,
        thickness: 1,
        space: 1,
      ),
    );
  }
}
