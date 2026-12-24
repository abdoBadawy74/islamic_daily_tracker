import 'package:flutter/material.dart';

/// Islamic-themed color palette
class AppColors {
  AppColors._();

  // Primary Colors
  static const Color primaryDark = Color(0xFF1B5E20);
  static const Color primary = Color(0xFF2E7D32);
  static const Color primaryLight = Color(0xFF4CAF50);
  static const Color emerald = Color(0xFF00897B);

  // Accent Colors
  static const Color gold = Color(0xFFD4A843);
  static const Color goldLight = Color(0xFFF0D78C);
  static const Color goldDark = Color(0xFFB8860B);

  // Background Colors
  static const Color background = Color(0xFFF5F0E8);
  static const Color surface = Color(0xFFFFFBF0);
  static const Color cardBg = Color(0xFFFFFFFF);

  // Text Colors
  static const Color textPrimary = Color(0xFF1A1A2E);
  static const Color textSecondary = Color(0xFF555555);
  // Darkened from #999999 so hint/caption text reaches 4.5:1 on white.
  static const Color textLight = Color(0xFF767676);
  static const Color textOnPrimary = Color(0xFFFFFFFF);

  // Status Colors
  static const Color success = Color(0xFF4CAF50);
  static const Color warning = Color(0xFFFFA726);
  static const Color error = Color(0xFFE53935);
  static const Color info = Color(0xFF42A5F5);

  // Prayer Status Colors
  static const Color onTime = Color(0xFF4CAF50);
  static const Color late_ = Color(0xFFFFA726);
  static const Color missed = Color(0xFFE53935);
  static const Color notRecorded = Color(0xFFBDBDBD);

  // Beige tones
  static const Color beige = Color(0xFFF5F0E8);
  static const Color beigeDark = Color(0xFFE8DCC8);
  static const Color beigeLight = Color(0xFFFAF6EF);

  // Deep greens used by the splash, launcher icon and hero surfaces.
  static const Color splashBackground = Color(0xFF0A3A23);
  static const Color deepGreen = Color(0xFF0B3D26);
  static const Color deepGreenLight = Color(0xFF11683F);

  // Surfaces & outlines
  static const Color surfaceMuted = Color(0xFFF0EADF);
  static const Color outline = Color(0xFFE2D6C1);
  static const Color outlineStrong = Color(0xFFCDBB9C);
  static const Color scrim = Color(0x99000000);

  // Tinted containers (backgrounds for chips, selected states, banners)
  static const Color primaryContainer = Color(0xFFDCEFDF);
  static const Color onPrimaryContainer = Color(0xFF0B3D26);
  static const Color goldContainer = Color(0xFFF8EDCF);
  static const Color onGoldContainer = Color(0xFF5A4106);

  /// Hero gradient used by headers and the splash.
  static const LinearGradient primaryGradient = LinearGradient(
    colors: [primaryDark, primary, emerald],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  /// Metallic gold gradient matching the app icon.
  static const LinearGradient goldGradient = LinearGradient(
    colors: [Color(0xFFFBEBB5), Color(0xFFE2B95A), Color(0xFFB07F22)],
    stops: [0, 0.45, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}
