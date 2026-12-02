import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../colors/app_colors.dart';
import '../constants/app_spacing.dart';
import '../typography/app_typography.dart';

/// Standardized, theme-aware desktop dropdown that opens cleanly below (or above
/// when near the bottom edge) the trigger at its exact width, with hover states,
/// selected-item highlighting, and bounded scrolling.
class AppDropdown<T> extends StatefulWidget {
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;
  final IconData? leadingIcon;
  final double height;
  final double maxMenuHeight;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? padding;

  const AppDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.leadingIcon,
    this.height = 44,
    this.maxMenuHeight = 280,
    this.backgroundColor,
    this.padding,
  });

  @override
  State<AppDropdown<T>> createState() => _AppDropdownState<T>();
}

class _AppDropdownState<T> extends State<AppDropdown<T>> {
  final LayerLink _layerLink = LayerLink();
  final FocusNode _focusNode = FocusNode();
  OverlayEntry? _overlayEntry;
  bool _isHovered = false;
  bool _isOpen = false;

  @override
  void dispose() {
    _removeOverlay(notify: false);
    _focusNode.dispose();
    super.dispose();
  }

  void _toggleMenu() {
    if (_isOpen) {
      _removeOverlay();
    } else {
      _showOverlay();
    }
  }

  void _removeOverlay({bool notify = true}) {
    _overlayEntry?.remove();
    _overlayEntry = null;
    if (notify && mounted && _isOpen) {
      setState(() => _isOpen = false);
    } else {
      _isOpen = false;
    }
  }

  void _showOverlay() {
    if (widget.items.isEmpty) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    final overlayBox =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (renderBox == null || overlayBox == null) return;

    final triggerSize = renderBox.size;
    final triggerPos = renderBox.localToGlobal(Offset.zero, ancestor: overlayBox);
    final screenSize = overlayBox.size;

    const double verticalGap = 6.0;
    const double screenMargin = 12.0;
    const double itemHeight = 40.0;
    const double menuPaddingVertical = 8.0;

    final estimatedContentHeight =
        (widget.items.length * itemHeight) + menuPaddingVertical;
    final spaceBelow =
        screenSize.height - (triggerPos.dy + triggerSize.height) - screenMargin - verticalGap;
    final spaceAbove = triggerPos.dy - screenMargin - verticalGap;

    final bool openUpward =
        spaceBelow < math.min(estimatedContentHeight, 160.0) &&
            spaceAbove > spaceBelow;

    final double availableHeight = math.max(
      120.0,
      openUpward ? spaceAbove : spaceBelow,
    );
    final double menuMaxHeight = math.min(
      widget.maxMenuHeight,
      math.min(estimatedContentHeight, availableHeight),
    );

    final double menuWidth = math.min(
      triggerSize.width,
      screenSize.width - (screenMargin * 2),
    );

    final double dx = triggerPos.dx.clamp(
      screenMargin,
      math.max(screenMargin, screenSize.width - menuWidth - screenMargin),
    );
    final double horizontalShift = dx - triggerPos.dx;

    final Offset offset = openUpward
        ? Offset(horizontalShift, -(menuMaxHeight + verticalGap))
        : Offset(horizontalShift, triggerSize.height + verticalGap);

    setState(() => _isOpen = true);
    _focusNode.requestFocus();

    _overlayEntry = OverlayEntry(
      builder: (overlayContext) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _removeOverlay,
              ),
            ),
            CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              offset: offset,
              child: Align(
                alignment: Alignment.topLeft,
                child: Material(
                  color: Colors.transparent,
                  child: _DropdownMenuOverlay<T>(
                    width: menuWidth,
                    maxHeight: menuMaxHeight,
                    items: widget.items,
                    selectedValue: widget.value,
                    isDark: isDark,
                    onSelect: (val) {
                      _removeOverlay();
                      widget.onChanged(val);
                    },
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    Overlay.of(context).insert(_overlayEntry!);
  }

  DropdownMenuItem<T>? _findSelectedItem() {
    for (final item in widget.items) {
      if (item.value == widget.value) return item;
    }
    return widget.items.isNotEmpty ? widget.items.first : null;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = widget.backgroundColor ??
        (isDark ? AppColors.darkCard : AppColors.lightSurface);
    final borderColor = _isOpen
        ? (isDark ? AppColors.darkBorderSelected : AppColors.lightBorderSelected)
        : (_isHovered
            ? (isDark ? AppColors.darkBorderHover : AppColors.lightBorderHover)
            : (isDark ? AppColors.darkBorder : AppColors.lightBorder));
    final textColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final iconColor = (_isHovered || _isOpen)
        ? (isDark ? AppColors.darkTextPrimary : AppColors.primary)
        : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary);

    final selectedItem = _findSelectedItem();

    return Focus(
      focusNode: _focusNode,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape &&
            _isOpen) {
          _removeOverlay();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: CompositedTransformTarget(
        link: _layerLink,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: GestureDetector(
            onTap: _toggleMenu,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: widget.height,
              padding: widget.padding ??
                  const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(
                  color: borderColor,
                  width: (_isHovered || _isOpen) ? 1.5 : 1,
                ),
                boxShadow: (_isHovered || _isOpen)
                    ? [
                        BoxShadow(
                          color: (isDark ? Colors.black : AppColors.primary)
                              .withValues(alpha: isDark ? 0.25 : 0.06),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  if (widget.leadingIcon != null) ...[
                    Icon(widget.leadingIcon, size: 17, color: iconColor),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: DefaultTextStyle.merge(
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: textColor,
                        fontFamily: AppTypography.fontFamily,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      child: selectedItem?.child ?? const SizedBox.shrink(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: _isOpen ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 150),
                    child: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: iconColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DropdownMenuOverlay<T> extends StatefulWidget {
  final double width;
  final double maxHeight;
  final List<DropdownMenuItem<T>> items;
  final T selectedValue;
  final bool isDark;
  final ValueChanged<T?> onSelect;

  const _DropdownMenuOverlay({
    required this.width,
    required this.maxHeight,
    required this.items,
    required this.selectedValue,
    required this.isDark,
    required this.onSelect,
  });

  @override
  State<_DropdownMenuOverlay<T>> createState() =>
      _DropdownMenuOverlayState<T>();
}

class _DropdownMenuOverlayState<T> extends State<_DropdownMenuOverlay<T>> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final menuBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Container(
      width: widget.width,
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: menuBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(color: borderColor, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.45 : 0.12),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Scrollbar(
        controller: _scrollController,
        thumbVisibility: widget.items.length > 6,
        child: ListView.builder(
          controller: _scrollController,
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          itemCount: widget.items.length,
          itemBuilder: (context, index) {
            final item = widget.items[index];
            final isSelected = item.value == widget.selectedValue;
            return _DropdownOptionTile<T>(
              item: item,
              isSelected: isSelected,
              isDark: isDark,
              onTap: item.enabled ? () => widget.onSelect(item.value) : null,
            );
          },
        ),
      ),
    );
  }
}

class _DropdownOptionTile<T> extends StatefulWidget {
  final DropdownMenuItem<T> item;
  final bool isSelected;
  final bool isDark;
  final VoidCallback? onTap;

  const _DropdownOptionTile({
    required this.item,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_DropdownOptionTile<T>> createState() => _DropdownOptionTileState<T>();
}

class _DropdownOptionTileState<T> extends State<_DropdownOptionTile<T>> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final isSelected = widget.isSelected;

    final bgColor = isSelected
        ? (isDark ? AppColors.darkActiveItemBg : AppColors.lightActiveItemBg)
        : (_isHovered
            ? (isDark ? AppColors.darkHover : AppColors.lightHover)
            : Colors.transparent);

    final textColor = isSelected
        ? (isDark ? AppColors.darkTextPrimary : AppColors.primary)
        : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary);

    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
          ),
          child: Row(
            children: [
              Expanded(
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                    color: textColor,
                    fontFamily: AppTypography.fontFamily,
                  ),
                  child: widget.item.child,
                ),
              ),
              if (isSelected) ...[
                const SizedBox(width: 8),
                Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
