import 'package:flutter/material.dart';

class AppTheme {
  // Blue Glass Theme (matching the image)
  static const Color bg = Color(0xFF1A2B4A); // Deep Blue
  static const Color surface = Color(0xFF2D4269); // Medium Blue
  static const Color card = Color(0xFF3D5278); // Light Blue-Gray
  static const Color primary = Color(0xFF6B8EC3); // Soft Blue
  static const Color primaryLight = Color(0xFF8AA8D1); // Light Blue
  static const Color accent = Color(0xFF5B7BA8); // Accent Blue
  static const Color accentLight = Color(0xFF7D9BC6); // Light Accent Blue
  static const Color success = Color(0xFF00E676); // Green
  static const Color warning = Color(0xFFFFA726); // Orange
  static const Color error = Color(0xFFFF5252); // Red
  static const Color textPrimary = Color(0xFFFFFFFF); // White
  static const Color textSecondary = Color(0xB3FFFFFF); // 70% white
  static const Color textTertiary = Color(0x80FFFFFF); // 50% white
  static const Color divider = Color(0x26FFFFFF); // rgba(255, 255, 255, 0.15)

  // Glass morphism colors (glassmorphism/isomorphic)
  static const Color glassLight = Color(
    0x26FFFFFF,
  ); // rgba(255, 255, 255, 0.15)
  static const Color glassMedium = Color(
    0x40FFFFFF,
  ); // rgba(255, 255, 255, 0.25)
  static const Color glassInput = Color(0x33FFFFFF); // rgba(255, 255, 255, 0.2)
  static const Color glassActive = Color(
    0x4DFFFFFF,
  ); // rgba(255, 255, 255, 0.3)

  // Button colors
  static const Color buttonBg = Color(0xFF5B7BA8); // Blue
  static const Color buttonText = Color(0xFFFFFFFF); // White

  // Overlay colors
  static const Color darkOverlay = Color(0x99000000); // rgba(0, 0, 0, 0.6)

  static final ThemeData vibesTheme = ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor: bg,
    primaryColor: primary,
    splashColor: primary.withValues(alpha: 0.1),
    textTheme: const TextTheme(
      titleLarge: TextStyle(
        fontSize: 28.0,
        fontWeight: FontWeight.bold,
        color: textPrimary,
      ),
      titleMedium: TextStyle(
        fontSize: 18.0,
        fontWeight: FontWeight.w600,
        color: textPrimary,
      ),
      bodyMedium: TextStyle(fontSize: 14.0, color: textSecondary),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: card,
      elevation: 6,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide.none,
      ),
    ),
  );
}
