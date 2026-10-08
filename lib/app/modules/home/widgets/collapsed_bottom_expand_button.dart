import 'package:flutter/material.dart';
import '../../../core/constants/app_spacing.dart';
import 'sidebar_toggle_icon.dart';

class CollapsedBottomExpandButton extends StatefulWidget {
  final VoidCallback onTap;
  final Color iconColor;
  final Color hoverColor;

  const CollapsedBottomExpandButton({
    super.key,
    required this.onTap,
    required this.iconColor,
    required this.hoverColor,
  });

  @override
  State<CollapsedBottomExpandButton> createState() =>
      _CollapsedBottomExpandButtonState();
}

class _CollapsedBottomExpandButtonState
    extends State<CollapsedBottomExpandButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Expand sidebar',
      preferBelow: false,
      verticalOffset: 20,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _isHovered = true),
        onExit: (_) => setState(() => _isHovered = false),
        child: GestureDetector(
          onTap: widget.onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeInOut,
            height: AppSpacing.sidebarItemHeight,
            margin: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: 2.0,
            ),
            decoration: BoxDecoration(
              color: _isHovered ? widget.hoverColor : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Center(
              child: Transform.flip(
                flipX: true,
                child: SidebarToggleIcon(
                  size: 20,
                  color: widget.iconColor,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
