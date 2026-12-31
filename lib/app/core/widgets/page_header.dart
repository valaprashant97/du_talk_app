import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../constants/app_spacing.dart';
import '../typography/app_typography.dart';

/// Standard page header used across desktop screens:
/// Title (24/600) & optional subtitle (13/400) on the left, main action on the right.
class PageHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final double compactBreakpoint;

  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.compactBreakpoint = 640,
  });

  @override
  Widget build(BuildContext context) {
    final titleBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTypography.pageTitle.copyWith(
            color: AppColors.textPrimary(context),
          ),
        ),
        if (subtitle != null && subtitle!.isNotEmpty) ...[
          AppSpacing.h4,
          Text(
            subtitle!,
            style: AppTypography.secondary.copyWith(
              color: AppColors.textSecondary(context),
            ),
          ),
        ],
      ],
    );

    if (trailing == null) return titleBlock;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < compactBreakpoint) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleBlock,
              AppSpacing.h12,
              trailing!,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: titleBlock),
            AppSpacing.w16,
            trailing!,
          ],
        );
      },
    );
  }
}
