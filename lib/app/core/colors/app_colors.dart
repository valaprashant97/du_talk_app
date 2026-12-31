import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  // Brand Accents
  static const Color primary = Color(0xFF242936);
  static const Color primaryDark = Color(0xFF1E2433);
  static const Color primaryHover = Color(0xFF181C26);
  static const Color primaryLight = Color(0xFFD4D4D8);
  static const Color primaryLightHover = Color(0xFFE4E4E7);
  static const Color primaryMuted = Color(0x1A242936);
  static const Color primarySoftLight = Color(0x14242936);
  static const Color primarySoftDark = Color(0x1FD4D4D8);

  // Light Theme Colors
  static const Color lightBackground = Color(0xFFF8FAFC);
  static const Color lightSidebar = Color(0xFFFFFFFF);
  static const Color lightSurface = Color(0xFFFFFFFF);
  static const Color lightSurfaceRaised = Color(0xFFFFFFFF);
  static const Color lightCard = Color(0xFFF1F5F9);
  static const Color lightBorder = Color(0xFFE2E8F0);
  static const Color lightBorderHover = Color(0xFFCBD5E1);
  static const Color lightBorderSelected = Color(0xFF475569);
  static const Color lightTextPrimary = Color(0xFF1E2433);
  static const Color lightTextSecondary = Color(0xFF475569);
  static const Color lightTextMuted = Color(0xFF64748B);
  static const Color lightHover = Color(0xFFF1F5F9);
  static const Color lightActiveItemBg = Color(0xFFE2E8F0);
  static const Color lightDisabled = Color(0xFFE2E8F0);
  static const Color lightDisabledText = Color(0xFF64748B);

  // Dark Theme Colors
  static const Color darkBackground = Color(0xFF0D0F15);
  static const Color darkSidebar = Color(0xFF11141C);
  static const Color darkSurface = Color(0xFF151821);
  static const Color darkSurfaceRaised = Color(0xFF1A1E2A);
  static const Color darkCard = Color(0xFF1C202C);
  static const Color darkBorder = Color(0xFF2A3142);
  static const Color darkBorderHover = Color(0xFF3F485E);
  static const Color darkBorderSelected = Color(0xFF6B768E);
  static const Color darkTextPrimary = Color(0xFFE2E8F0);
  static const Color darkTextSecondary = Color(0xFF94A3B8);
  static const Color darkTextMuted = Color(0xFF8594A8);
  static const Color darkHover = Color(0xFF1E2331);
  static const Color darkActiveItemBg = Color(0xFF252B3B);
  static const Color darkDisabled = Color(0xFF1E2330);
  static const Color darkDisabledText = Color(0xFF64748B);

  // Status & Semantic Accents
  static const Color success = Color(0xFF16A34A);
  static const Color successDark = Color(0xFF22C55E);
  static const Color warning = Color(0xFFD97706);
  static const Color warningDark = Color(0xFFFBBF24);
  static const Color error = Color(0xFFDC2626);
  static const Color errorHover = Color(0xFFB91C1C);
  static const Color errorDark = Color(0xFFEF4444);
  static const Color info = Color(0xFF64748B);
  static const Color snackbarBg = Color(0xFF1E2433);

  // Shimmer & Activity Heatmap Tokens
  static const Color shimmerBaseDark = Color(0xFF232838);
  static const Color shimmerHighlightDark = Color(0xFF384358);
  static const Color heatmapDarkLevel1 = Color(0xFF384358);
  static const Color heatmapDarkLevel2 = Color(0xFF5A6B88);
  static const Color heatmapDarkLevel3 = Color(0xFF8E9EB8);

  static bool isDark(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark;
  }

  // Dynamic Theme Helpers
  static Color background(BuildContext context) =>
      isDark(context) ? darkBackground : lightBackground;

  static Color surface(BuildContext context) =>
      isDark(context) ? darkSurface : lightSurface;

  static Color card(BuildContext context) =>
      isDark(context) ? darkCard : lightCard;

  static Color hover(BuildContext context) =>
      isDark(context) ? darkHover : lightHover;

  static Color activeItemBg(BuildContext context) =>
      isDark(context) ? darkActiveItemBg : lightActiveItemBg;

  static Color textPrimary(BuildContext context) =>
      isDark(context) ? darkTextPrimary : lightTextPrimary;

  static Color textSecondary(BuildContext context) =>
      isDark(context) ? darkTextSecondary : lightTextSecondary;

  static Color textMuted(BuildContext context) =>
      isDark(context) ? darkTextMuted : lightTextMuted;

  static Color accent(BuildContext context) =>
      isDark(context) ? primaryLight : primary;

  static Color successFor(bool isDarkMode) =>
      isDarkMode ? successDark : success;

  static Color warningFor(bool isDarkMode) =>
      isDarkMode ? warningDark : warning;

  // Dynamic Theme Border Helpers
  static Color surfaceRaised(BuildContext context) =>
      isDark(context) ? darkSurfaceRaised : lightSurfaceRaised;

  static Color primarySoft(BuildContext context) =>
      isDark(context) ? primarySoftDark : primarySoftLight;

  static Color disabled(BuildContext context) =>
      isDark(context) ? darkDisabled : lightDisabled;

  static Color disabledText(BuildContext context) =>
      isDark(context) ? darkDisabledText : lightDisabledText;

  static Color errorFor(bool isDarkMode) => isDarkMode ? errorDark : error;

  static Color border(BuildContext context) =>
      isDark(context) ? darkBorder : lightBorder;

  static Color borderHover(BuildContext context) =>
      isDark(context) ? darkBorderHover : lightBorderHover;

  static Color borderSelected(BuildContext context) =>
      isDark(context) ? darkBorderSelected : lightBorderSelected;
}
