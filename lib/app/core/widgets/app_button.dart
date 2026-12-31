import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../constants/app_durations.dart';
import '../constants/app_spacing.dart';
import '../typography/app_typography.dart';

enum AppButtonVariant { primary, secondary, text, destructive }

enum AppButtonSize { compact, normal, large }

/// Standardized desktop button with strict height, padding, hover, focus,
/// and disabled states.
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  final bool isLoading;
  final bool expand;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.normal,
    this.icon,
    this.isLoading = false,
    this.expand = false,
  });

  double get _height {
    switch (size) {
      case AppButtonSize.compact:
        return AppSpacing.buttonHeightCompact;
      case AppButtonSize.normal:
        return AppSpacing.buttonHeight;
      case AppButtonSize.large:
        return AppSpacing.buttonHeightPrimary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final effectiveOnPressed = isLoading ? null : onPressed;

    final primaryBg = isDark ? AppColors.primaryLight : AppColors.primary;
    final primaryHoverBg =
        isDark ? AppColors.primaryLightHover : AppColors.primaryHover;
    final onPrimary = isDark ? AppColors.darkBackground : Colors.white;
    final border = AppColors.border(context);
    final borderHover = AppColors.borderHover(context);
    final borderSelected = AppColors.borderSelected(context);
    final hoverTint = AppColors.hover(context);
    final primarySoft = AppColors.primarySoft(context);
    final disabledBg = AppColors.disabled(context);
    final disabledText = AppColors.disabledText(context);
    final textPrimary = AppColors.textPrimary(context);

    final style = ButtonStyle(
      animationDuration: AppDurations.resolve(context, AppDurations.hover),
      elevation: WidgetStateProperty.all(0),
      minimumSize: WidgetStateProperty.all(
        Size(expand ? double.infinity : AppSpacing.buttonMinWidth, _height),
      ),
      maximumSize: WidgetStateProperty.all(
        Size(expand ? double.infinity : double.infinity, _height),
      ),
      padding: WidgetStateProperty.all(
        const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      ),
      textStyle: WidgetStateProperty.all(AppTypography.buttonText),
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
        final disabled = states.contains(WidgetState.disabled);
        final hovered = states.contains(WidgetState.hovered);
        final pressed = states.contains(WidgetState.pressed);

        switch (variant) {
          case AppButtonVariant.primary:
            if (disabled) return disabledBg;
            return (hovered || pressed) ? primaryHoverBg : primaryBg;
          case AppButtonVariant.destructive:
            if (disabled) return disabledBg;
            return (hovered || pressed)
                ? AppColors.errorHover
                : AppColors.error;
          case AppButtonVariant.secondary:
          case AppButtonVariant.text:
            if (disabled) return Colors.transparent;
            if (pressed) return primarySoft;
            if (hovered) return hoverTint;
            return Colors.transparent;
        }
      }),
      foregroundColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.disabled)) return disabledText;
        switch (variant) {
          case AppButtonVariant.primary:
            return onPrimary;
          case AppButtonVariant.destructive:
            return Colors.white;
          case AppButtonVariant.secondary:
          case AppButtonVariant.text:
            return textPrimary;
        }
      }),
      side: WidgetStateProperty.resolveWith((states) {
        final disabled = states.contains(WidgetState.disabled);
        final focused = states.contains(WidgetState.focused);
        final hovered = states.contains(WidgetState.hovered);

        if (variant == AppButtonVariant.secondary) {
          if (disabled) {
            return BorderSide(color: border.withValues(alpha: 0.6), width: 1);
          }
          if (focused) return BorderSide(color: borderSelected, width: 1.5);
          if (hovered) return BorderSide(color: borderHover, width: 1);
          return BorderSide(color: border, width: 1);
        }
        if (focused && !disabled) {
          return BorderSide(color: borderSelected, width: 2);
        }
        return BorderSide.none;
      }),
    );

    final child = isLoading
        ? SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(
                variant == AppButtonVariant.primary
                    ? onPrimary
                    : (variant == AppButtonVariant.destructive
                        ? Colors.white
                        : textPrimary),
              ),
            ),
          )
        : Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 18),
                AppSpacing.w8,
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );

    switch (variant) {
      case AppButtonVariant.primary:
      case AppButtonVariant.destructive:
        return ElevatedButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: child,
        );
      case AppButtonVariant.secondary:
        return OutlinedButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: child,
        );
      case AppButtonVariant.text:
        return TextButton(
          onPressed: effectiveOnPressed,
          style: style,
          child: child,
        );
    }
  }
}
