import 'package:flutter/material.dart';

/// Centralized animation durations for the desktop UI.
/// Always check [resolve] to respect the OS reduce-motion accessibility setting.
class AppDurations {
  AppDurations._();

  static const Duration instant = Duration.zero;
  static const Duration hover = Duration(milliseconds: 120);
  static const Duration selection = Duration(milliseconds: 160);
  static const Duration transition = Duration(milliseconds: 180);
  static const Duration page = Duration(milliseconds: 200);
  static const Duration tooltipDelay = Duration(milliseconds: 400);

  /// Returns [Duration.zero] when the platform requests reduced motion.
  static Duration resolve(BuildContext context, Duration normal) {
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return disableAnimations ? Duration.zero : normal;
  }
}
