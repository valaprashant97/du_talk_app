import 'package:flutter/material.dart';
import '../../../core/constants/app_spacing.dart';
import 'sidebar_toggle_icon.dart';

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
    return MouseRegion(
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
          alignment: Alignment.center,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 150),
            child: _isHovered
                ? Transform.flip(
                    key: const ValueKey('expand_icon'),
                    flipX: true,
                    child: SidebarToggleIcon(
                      size: 22,
                      color: widget.iconColor,
                    ),
                  )
                : Image.asset(
                    key: const ValueKey('app_logo'),
                    'assets/app_logo/logo.png',
                    width: 28,
                    height: 28,
                    fit: BoxFit.contain,
                  ),
          ),
        ),
      ),
    );
  }
}
