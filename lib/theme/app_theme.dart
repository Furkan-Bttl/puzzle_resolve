import 'package:flutter/material.dart';

class AppTheme {
  // Light Mode Palette (Editorial Ink & Sage)
  static const Color primaryLight = Color(0xFF2B4C7E);   // Deep Ink Blue
  static const Color secondaryLight = Color(0xFF2E7D5B); // Muted Sage Green
  static const Color paperBackground = Color(0xFFECEEF2);
  static const Color surfaceWhite = Color(0xFFFFFFFF);
  static const Color inkDark = Color(0xFF1A1D24);
  static const Color inkMuted = Color(0xFF64748B);

  // Dark Mode Palette (Tinted Slate + Softened Accents)
  static const Color primaryDark = Color(0xFF6B93D6);    // Soft Steel Blue
  static const Color secondaryDark = Color(0xFF52B788);  // Soft Sage
  static const Color darkBackground = Color(0xFF13161C);
  static const Color darkSurface = Color(0xFF1D222B);

  // Backward-compatible aliases (so existing references update instantly)
  static const Color primaryPurple = primaryLight;
  static const Color accentTurquoise = secondaryLight;

  static ThemeData get lightTheme {
    const colorScheme = ColorScheme.light(
      primary: primaryLight,
      onPrimary: Colors.white,
      secondary: secondaryLight,
      onSecondary: Colors.white,
      surface: surfaceWhite,
      onSurface: inkDark,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: inkDark,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: surfaceWhite.withValues(alpha: 0.95),
        elevation: 1,
        shadowColor: Colors.black12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.black.withValues(alpha: 0.06)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surfaceWhite.withValues(alpha: 0.97),
        indicatorColor: primaryLight.withValues(alpha: 0.14),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: primaryLight);
          }
          return const IconThemeData(color: inkMuted);
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: primaryLight,
            );
          }
          return const TextStyle(fontSize: 12, color: inkMuted);
        }),
      ),
    );
  }

  static ThemeData get darkTheme {
    const colorScheme = ColorScheme.dark(
      primary: primaryDark,
      onPrimary: Color(0xFF0F172A),
      secondary: secondaryDark,
      onSecondary: Color(0xFF0F172A),
      surface: darkSurface,
      onSurface: Color(0xFFE2E8F0),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: Colors.transparent,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.transparent,
        foregroundColor: Color(0xFFE2E8F0),
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      cardTheme: CardThemeData(
        color: darkSurface.withValues(alpha: 0.94),
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: Colors.white.withValues(alpha: 0.07)),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: darkSurface.withValues(alpha: 0.97),
        indicatorColor: primaryDark.withValues(alpha: 0.22),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const IconThemeData(color: primaryDark);
          }
          return const IconThemeData(color: Color(0xFF94A3B8));
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: primaryDark,
            );
          }
          return const TextStyle(fontSize: 12, color: Color(0xFF94A3B8));
        }),
      ),
    );
  }
}