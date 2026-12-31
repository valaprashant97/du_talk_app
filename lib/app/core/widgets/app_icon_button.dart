import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../constants/app_durations.dart';
import '../constants/app_spacing.dart';

/// Standard 36×36 icon-only desktop button with tooltip and subtle 120ms hover.
class AppIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;
  final double iconSize;

  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.iconSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    final hoverTint = AppColors.hover(context);
    final primarySoft = AppColors.primarySoft(context);
    final disabledColor = AppColors.disabledText(context);
    final activeColor = color ?? AppColors.textSecondary(context);

    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: iconSize),
      style: ButtonStyle(
        animationDuration: AppDurations.resolve(context, AppDurations.hover),
        fixedSize: WidgetStateProperty.all(
          const Size(AppSpacing.iconButtonSize, AppSpacing.iconButtonSize),
        ),
        padding: WidgetStateProperty.all(EdgeInsets.zero),
        shape: WidgetStateProperty.all(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          ),
        ),
        overlayColor: WidgetStateProperty.all(Colors.transparent),
        mouseCursor: WidgetStateProperty.resolveWith((states) =>
            states.contains(WidgetState.disabled)
                ? SystemMouseCursors.basic
                : SystemMouseCursors.click),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return Colors.transparent;
          if (states.contains(WidgetState.pressed)) return primarySoft;
          if (states.contains(WidgetState.hovered)) return hoverTint;
          return Colors.transparent;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) return disabledColor;
          if (states.contains(WidgetState.hovered)) {
            return color ?? AppColors.textPrimary(context);
          }
          return activeColor;
        }),
      ),
    );
  }
}
