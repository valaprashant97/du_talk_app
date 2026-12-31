import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../constants/app_durations.dart';
import '../constants/app_spacing.dart';
import '../typography/app_typography.dart';

/// Standard desktop list row: minHeight 44, no border, subtle 120ms hover tint
/// only when [onTap] is non-null, ellipsis for long text.
class AppListRow extends StatefulWidget {
  final Widget? leading;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool selected;
  final bool muted;
  final EdgeInsetsGeometry padding;

  const AppListRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.selected = false,
    this.muted = false,
    this.padding = const EdgeInsets.symmetric(
      horizontal: AppSpacing.md,
      vertical: AppSpacing.sm,
    ),
  });

  @override
  State<AppListRow> createState() => _AppListRowState();
}

class _AppListRowState extends State<AppListRow> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isClickable = widget.onTap != null;
    final bg = widget.selected
        ? AppColors.primarySoft(context)
        : (isClickable && _isHovered
            ? AppColors.hover(context)
            : Colors.transparent);

    final titleColor = widget.muted
        ? AppColors.textMuted(context)
        : AppColors.textPrimary(context);

    final row = AnimatedContainer(
      duration: AppDurations.resolve(context, AppDurations.hover),
      constraints: const BoxConstraints(minHeight: AppSpacing.listRowMinHeight),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
      child: Row(
        children: [
          if (widget.leading != null) ...[
            widget.leading!,
            AppSpacing.w8,
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.body.copyWith(
                    fontWeight:
                        widget.selected ? FontWeight.w600 : FontWeight.w500,
                    color: titleColor,
                  ),
                ),
                if (widget.subtitle != null && widget.subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    widget.subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.caption.copyWith(
                      color: AppColors.textSecondary(context),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (widget.trailing != null) ...[
            AppSpacing.w12,
            widget.trailing!,
          ],
        ],
      ),
    );

    if (!isClickable) return row;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: row,
      ),
    );
  }
}
