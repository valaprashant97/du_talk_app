import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand Accents
  static const Color primary = Color(0xFF242936);
  static const Color primaryDark = Color(0xFF1E2433);
  static const Color primaryLight = Color(0xFFD4D4D8);
  static const Color primaryMuted = Color(0x1A242936);

  // Light Theme Colors
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSidebar = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFF1F5F9);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightBorderHover = Color(0xFFCBD5E1);
  static const Color lightBorderSelected = Color(0xFF475569);
  static const Color lightTextPrimary = Color(0xFF1E2433);
  static const Color lightTextSecondary = Color(0xFF475569);
  static const Color lightTextMuted = Color(0xFF94A3B8);
  static const Color lightHover = Color(0xFFF1F5F9);
  static const Color lightActiveItemBg = Color(0xFFE2E8F0);

  // Dark Theme Colors
  static const Color darkBackground = Color(0xFF0D0F15);
  static const Color darkSidebar = Color(0xFF11141C);
  static const Color darkSurface = Color(0xFF151821);
  static const Color darkCard = Color(0xFF1C202C);
  static const Color darkBorder = Color(0xFF2A3142);
  static const Color darkBorderHover = Color(0xFF3F485E);
  static const Color darkBorderSelected = Color(0xFF6B768E);
  static const Color darkTextPrimary = Color(0xFFE2E8F0);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTextMuted = Color(0xFF64748B);
  static const Color darkHover = Color(0xFF1C202C);
  static const Color darkActiveItemBg = Color(0xFF222736);

  // Status Colors
  static const Color success = Color(0xFF242936);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF94A3B8);

  static bool isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  // Dynamic Theme Border Helpers
  static Color border(BuildContext context) =>
      isDark(context) ? darkBorder : lightBorder;

  static Color borderHover(BuildContext context) =>
      isDark(context) ? darkBorderHover : lightBorderHover;

  static Color borderSelected(BuildContext context) =>
      isDark(context) ? darkBorderSelected : lightBorderSelected;
}
