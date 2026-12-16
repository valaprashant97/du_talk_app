import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../../../core/widgets/responsive_section_header.dart';

class SettingsSectionHeader extends StatelessWidget {
  final IconData? icon;
  final String title;
  final String subtitle;
  final String? badgeText;
  final Widget? trailing;
  final double compactBreakpoint;

  const SettingsSectionHeader({
    super.key,
    this.icon,
    required this.title,
    required this.subtitle,
    this.badgeText,
    this.trailing,
    this.compactBreakpoint = 480.0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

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

    final titleWidget = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            title,
            style: AppTypography.sectionTitle.copyWith(
              color: isDark
                  ? AppColors.darkTextPrimary
                  : AppColors.lightTextPrimary,
              fontWeight: FontWeight.w700,
            ),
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
              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
            ),
            child: Text(
              badgeText!,
              style: AppTypography.badgeText.copyWith(
                color: isDark ? AppColors.primaryLight : AppColors.primaryDark,
                fontSize: 11,
              ),
            ),
          ),
        ],
      ],
    );

    return ResponsiveSectionHeader(
      leading: iconWidget,
      title: titleWidget,
      subtitle: subtitle,
      subtitleStyle: AppTypography.cardSubtitle.copyWith(
        color:
            isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary,
      ),
      titleSubtitleGap: 3.0,
      trailing: trailing,
      compactBreakpoint: compactBreakpoint,
    );
  }
}
