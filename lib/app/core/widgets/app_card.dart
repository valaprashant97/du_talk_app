import 'package:flutter/material.dart';
import '../colors/app_colors.dart';
import '../constants/app_durations.dart';
import '../constants/app_spacing.dart';

/// Standard desktop card: 1px low-contrast border, radius 12, no shadow.
/// Hover border shift only appears when [onTap] is non-null.
class AppCard extends StatefulWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final bool selected;

  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpacing.lg),
    this.onTap,
    this.color,
    this.selected = false,
  });

  @override
  State<AppCard> createState() => _AppCardState();
}

class _AppCardState extends State<AppCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isClickable = widget.onTap != null;
    final bg = widget.color ?? AppColors.surface(context);
    final borderColor = widget.selected
        ? AppColors.borderSelected(context)
        : (isClickable && _isHovered
            ? AppColors.borderHover(context)
            : AppColors.border(context));

    final card = AnimatedContainer(
      duration: AppDurations.resolve(context, AppDurations.hover),
      padding: widget.padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: widget.child,
    );

    if (!isClickable) return card;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: card,
      ),
    );
  }
}
