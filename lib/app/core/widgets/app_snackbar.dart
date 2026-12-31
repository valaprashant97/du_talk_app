import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../colors/app_colors.dart';
import '../constants/app_durations.dart';
import '../constants/app_spacing.dart';
import '../typography/app_typography.dart';

/// Global desktop toast/snackbar helper used across the entire application.
///
/// Renders a sleek, non-blocking, theme-aware floating toast anchored to the
/// **top-right** corner so it never covers bottom controls (like the mic/mode
/// bar, tip line, or transcript input). Automatically replaces any active toast
/// to prevent stacking or overlap.
class AppSnackbar {
  AppSnackbar._();

  static const Color backgroundColor = AppColors.snackbarBg;
  static const Color textColor = Colors.white;
  static const Duration defaultDuration = Duration(seconds: 4);
  static const double maxWidth = 380.0;

  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  static void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    try {
      _activeEntry?.remove();
    } catch (_) {}
    _activeEntry = null;
  }

  static void show(
    String message, {
    Duration duration = defaultDuration,
    BuildContext? context,
  }) {
    final cleanMessage = message.trim();
    if (cleanMessage.isEmpty) return;

    final targetContext = context ?? Get.overlayContext ?? Get.context;
    if (targetContext == null) return;

    if (Get.isSnackbarOpen) {
      Get.closeAllSnackbars();
    }

    final overlay = Overlay.maybeOf(targetContext, rootOverlay: true) ??
        Overlay.maybeOf(targetContext);

    if (overlay == null) {
      final messenger = ScaffoldMessenger.maybeOf(targetContext);
      if (messenger == null) return;
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            cleanMessage,
            style: AppTypography.secondary.copyWith(color: textColor),
          ),
          backgroundColor: backgroundColor,
          behavior: SnackBarBehavior.floating,
          elevation: 4,
          duration: duration,
        ),
      );
      return;
    }

    dismiss();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) {
        return _DesktopToastOverlay(
          message: cleanMessage,
          duration: duration,
          onDismiss: () {
            if (_activeEntry == entry) {
              dismiss();
            }
          },
        );
      },
    );

    _activeEntry = entry;
    overlay.insert(entry);
    _dismissTimer = Timer(duration, () {
      if (_activeEntry == entry) {
        dismiss();
      }
    });
  }
}

class _DesktopToastOverlay extends StatefulWidget {
  final String message;
  final Duration duration;
  final VoidCallback onDismiss;

  const _DesktopToastOverlay({
    required this.message,
    required this.duration,
    required this.onDismiss,
  });

  @override
  State<_DesktopToastOverlay> createState() => _DesktopToastOverlayState();
}

class _DesktopToastOverlayState extends State<_DesktopToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _fade;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDurations.transition,
    );
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.15),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) {
      _controller.duration = Duration.zero;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bg = isDark ? AppColors.darkSurfaceRaised : AppColors.lightSurface;
    final border = AppColors.border(context);
    final textPrimary = AppColors.textPrimary(context);
    final textSecondary = AppColors.textSecondary(context);

    return SafeArea(
      child: Align(
        alignment: Alignment.topRight,
        child: Padding(
          padding: const EdgeInsets.only(
            top: AppSpacing.lg,
            right: AppSpacing.lg,
            left: AppSpacing.lg,
          ),
          child: FadeTransition(
            opacity: _fade,
            child: SlideTransition(
              position: _slide,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSnackbar.maxWidth,
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.sm,
                      AppSpacing.md,
                    ),
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                      border: Border.all(color: border, width: 1),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.42 : 0.12,
                          ),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.only(top: 2, right: 8),
                            child: Text(
                              widget.message,
                              style: AppTypography.secondary.copyWith(
                                color: textPrimary,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 24,
                          height: 24,
                          child: IconButton(
                            onPressed: widget.onDismiss,
                            tooltip: 'Dismiss',
                            padding: EdgeInsets.zero,
                            iconSize: 16,
                            style: IconButton.styleFrom(
                              foregroundColor: textSecondary,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppSpacing.radiusChip,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.close_rounded, size: 16),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
