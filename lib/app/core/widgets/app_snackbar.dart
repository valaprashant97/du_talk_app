import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../colors/app_colors.dart';

/// Global minimalist snackbar helper used across the entire application.
///
/// Renders a rectangular, full-width, bottom-anchored dark charcoal bar
/// (`#323232`) with white text and zero rounded corners, borders, shadows,
/// or icons. Automatically clears any active snackbar to prevent overlap.
class AppSnackbar {
  AppSnackbar._();

  static const Color backgroundColor = AppColors.snackbarBg;
  static const Color textColor = Colors.white;
  static const Duration defaultDuration = Duration(seconds: 3);

  static void show(
    String message, {
    Duration duration = defaultDuration,
    BuildContext? context,
  }) {
    final cleanMessage = message.trim();
    if (cleanMessage.isEmpty) return;

    final targetContext = context ?? Get.context ?? Get.overlayContext;
    if (targetContext == null) return;

    final messenger = ScaffoldMessenger.maybeOf(targetContext);
    if (messenger != null) {
      if (Get.isSnackbarOpen) {
        Get.closeAllSnackbars();
      }
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            cleanMessage,
            textAlign: TextAlign.left,
            style: const TextStyle(
              color: textColor,
              fontSize: 14,
              fontWeight: FontWeight.w400,
              height: 1.35,
            ),
          ),
          backgroundColor: backgroundColor,
          behavior: SnackBarBehavior.fixed,
          elevation: 0,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          duration: duration,
        ),
      );
      return;
    }

    if (Get.overlayContext == null) return;
    if (Get.isSnackbarOpen) {
      Get.closeAllSnackbars();
    }
    Get.rawSnackbar(
      messageText: Text(
        cleanMessage,
        textAlign: TextAlign.left,
        style: const TextStyle(
          color: textColor,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          height: 1.35,
        ),
      ),
      backgroundColor: backgroundColor,
      borderRadius: 0,
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      snackPosition: SnackPosition.BOTTOM,
      snackStyle: SnackStyle.GROUNDED,
      boxShadows: const [],
      borderWidth: 0,
      duration: duration,
      animationDuration: const Duration(milliseconds: 220),
      isDismissible: true,
    );
  }
}
