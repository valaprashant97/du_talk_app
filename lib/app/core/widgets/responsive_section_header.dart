import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../constants/app_spacing.dart';
import '../typography/app_typography.dart';

/// A reusable responsive section header that places [title] and [subtitle]
/// on the left and an optional [trailing] control (such as a segmented
/// selector) vertically centered on the right, stacking the control below on
/// narrower viewports.
class ResponsiveSectionHeader extends StatelessWidget {
  final Widget? leading;
  final Widget title;
  final String subtitle;
  final TextStyle? subtitleStyle;
  final double titleSubtitleGap;
  final Widget? trailing;
  final double compactBreakpoint;
  final double trailingSpacing;
  final double compactSpacing;

  const ResponsiveSectionHeader({
    super.key,
    this.leading,
    required this.title,
    required this.subtitle,
    this.subtitleStyle,
    this.titleSubtitleGap = 4.0,
    this.trailing,
    this.compactBreakpoint = 520.0,
    this.trailingSpacing = AppSpacing.lg,
    this.compactSpacing = AppSpacing.lg,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final titleColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        SizedBox(height: titleSubtitleGap),
        Text(
          subtitle,
          style: subtitleStyle ??
              AppTypography.settingsHeaderSubtitle.copyWith(
                color: secondaryTextColor,
              ),
        ),
      ],
    );

    final Widget leftContent = leading != null
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              leading!,
              AppSpacing.w16,
              Expanded(child: titleColumn),
            ],
          )
        : titleColumn;

    if (trailing == null) {
      return leftContent;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < compactBreakpoint) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              leftContent,
              SizedBox(height: compactSpacing),
              trailing!,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: leftContent),
            SizedBox(width: trailingSpacing),
            trailing!,
          ],
        );
      },
    );
  }
}
