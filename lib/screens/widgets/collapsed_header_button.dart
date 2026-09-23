import 'package:flutter/material.dart';
import '../../core/app_spacing.dart';
import 'sidebar_toggle_icon.dart';

/// Collapsed header button showing the DuTalk logo by default,
/// and smoothly transitioning to the Expand Sidebar icon on mouse hover.
class CollapsedHeaderButton extends StatefulWidget {
  final VoidCallback onTap;
  final Color iconColor;
  final Color hoverColor;

  const CollapsedHeaderButton({
    super.key,
    required this.onTap,
    required this.iconColor,
    required this.hoverColor,
  });

  @override
  State<CollapsedHeaderButton> createState() => _CollapsedHeaderButtonState();
}

class _CollapsedHeaderButtonState extends State<CollapsedHeaderButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Expand sidebar',
      preferBelow: false,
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
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: _isHovered ? widget.hoverColor : Colors.transparent,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 160),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: child,
                ),
                child: _isHovered
                    ? SidebarToggleIcon(
                        key: const ValueKey('expand_icon'),
                        size: 20,
                        color: widget.iconColor,
                      )
                    : Image.asset(
                        'assets/app_logo/logo.png',
                        key: const ValueKey('dutalk_logo'),
                        width: 32,
                        height: 32,
                        fit: BoxFit.contain,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
