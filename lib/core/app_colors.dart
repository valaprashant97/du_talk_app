import 'package:flutter/material.dart';

/// Professional theme colors for DuTalk, adopting ProTalk's balanced
/// minimalist monochrome and charcoal-slate aesthetic (no harsh saturated blue).
class AppColors {
  AppColors._();

  // Brand Accents (ProTalk Balanced Charcoal & Soft Zinc Palette)
  static const Color primary = Color(0xFF242936); // Softened Deep Charcoal-Slate
  static const Color primaryDark = Color(0xFF1E2433); // Deep Charcoal
  static const Color primaryLight = Color(0xFFD4D4D8); // Soft Zinc 300 (Subdued White)
  static const Color primaryMuted = Color(0x1A242936);

  // Light Theme Colors (Clean Minimalist White & Softened Charcoal)
  static const Color lightBackground = Color(0xFFF8FAFC); // Slate 50
  static const Color lightSidebar = Color(0xFFFFFFFF); // Pure White Surface
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFF1F5F9); // Slate 100
  static const Color lightBorder = Color(0xFFE2E8F0); // Slate 200 Border
  static const Color lightTextPrimary = Color(0xFF1E2433); // Softened Deep Charcoal
  static const Color lightTextSecondary = Color(0xFF475569); // Slate 600
  static const Color lightTextMuted = Color(0xFF94A3B8); // Slate 400
  static const Color lightHover = Color(0xFFF1F5F9);
  static const Color lightActiveItemBg = Color(0xFFE2E8F0); // Slate 200 active background

  // Dark Theme Colors (Comfortable Softened Off-White & Deep Obsidian)
  static const Color darkBackground = Color(0xFF0D0F15); // Deep Obsidian Background
  static const Color darkSidebar = Color(0xFF11141C);
  static const Color darkSurface = Color(0xFF151821); // Rich Elevated Charcoal
  static const Color darkCard = Color(0xFF1C202C); // Deep Slate Card Surface
  static const Color darkBorder = Color(0xFF262B38); // Soft Defined Border
  static const Color darkTextPrimary = Color(0xFFE2E8F0); // Soft Low-Glare Off-White
  static const Color darkTextSecondary = Color(0xFF94A3B8); // Slate 400
  static const Color darkTextMuted = Color(0xFF64748B); // Slate 500
  static const Color darkHover = Color(0xFF1C202C);
  static const Color darkActiveItemBg = Color(0xFF222736); // Deep Slate active button/item background

  // Semantic Status Colors (ProTalk)
  static const Color success = Color(0xFF22C55E);
  static const Color warning = Color(0xFFF59E0B);
  static const Color error = Color(0xFFEF4444);
  static const Color info = Color(0xFF94A3B8);

  // Helper
  static bool isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }
}
