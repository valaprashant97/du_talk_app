import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';

class SettingsSectionHeader extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String subtitle;
  final String? badgeText;
  final Widget? trailing;

  const SettingsSectionHeader({
    super.key,
    this.icon,
    required this.title,
    required this.subtitle,
    this.badgeText,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 620;

        Widget? iconWidget;
        if (icon != null) {
          iconWidget = Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.primary.withValues(alpha: 0.18)
                  : AppColors.primaryMuted,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: isDark ? 0.35 : 0.2),
                width: 1,
              ),
            ),
            child: Icon(
              icon,
              size: 20,
              color: isDark ? AppColors.primaryLight : AppColors.primary,
            ),
          );
        }

        final titleColumn = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  title,
                  style: AppTypography.sectionTitle.copyWith(
                    color: isDark
                        ? AppColors.darkTextPrimary
                        : AppColors.lightTextPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (badgeText != null) ...[
                  AppSpacing.w8,
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.15),
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusFull),
                    ),
                    child: Text(
                      badgeText!,
                      style: AppTypography.badgeText.copyWith(
                        color: isDark
                            ? AppColors.primaryLight
                            : AppColors.primaryDark,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 3),
            Text(
              subtitle,
              style: AppTypography.cardSubtitle.copyWith(
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ],
        );

        if (trailing == null) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (iconWidget != null) ...[
                iconWidget,
                AppSpacing.w16,
              ],
              Expanded(child: titleColumn),
            ],
          );
        }

        if (isCompact) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (iconWidget != null) ...[
                    iconWidget,
                    AppSpacing.w16,
                  ],
                  Expanded(child: titleColumn),
                ],
              ),
              AppSpacing.h16,
              trailing!,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (iconWidget != null) ...[
              iconWidget,
              AppSpacing.w16,
            ],
            Expanded(child: titleColumn),
            AppSpacing.w16,
            trailing!,
          ],
        );
      },
    );
  }
}
