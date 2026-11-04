import 'dart:io' show Platform;
import 'dart:math' as math;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../colors/app_colors.dart';
import '../constants/app_spacing.dart';

/// Controller managing the state of an [AppProgressDialog].
/// Enables dynamic stage updates, messages, progress percentage,
/// and completion status from any async task or background service.
class AppProgressDialogController extends ChangeNotifier {
  String title;
  String? message;
  double? progress;
  int currentStageIndex;
  List<String> _stages;
  bool _isCompleted = false;
  bool _isError = false;
  String? _errorMessage;

  AppProgressDialogController({
    this.title = 'Processing...',
    this.message,
    this.progress,
    this.currentStageIndex = 0,
    List<String> stages = const [],
  }) : _stages = List.unmodifiable(stages);

  List<String> get stages => _stages;
  bool get isCompleted => _isCompleted;
  bool get isError => _isError;
  String? get errorMessage => _errorMessage;

  /// Updates the dialog stage with new title, subtext, progress percentage, and stage index.
  void updateStage({
    required String title,
    String? message,
    double? progress,
    int? stageIndex,
  }) {
    this.title = title;
    if (message != null) this.message = message;
    if (progress != null) this.progress = progress.clamp(0.0, 1.0);
    if (stageIndex != null) currentStageIndex = stageIndex;
    _isError = false;
    notifyListeners();
  }

  /// Updates only the progress percentage (0.0 to 1.0).
  void updateProgress(double value) {
    progress = value.clamp(0.0, 1.0);
    notifyListeners();
  }

  /// Sets stages list dynamically.
  void setStages(List<String> newStages) {
    _stages = List.unmodifiable(newStages);
    notifyListeners();
  }

  /// Marks the task as completed.
  void complete({String? title, String? message}) {
    if (title != null) this.title = title;
    if (message != null) this.message = message;
    progress = 1.0;
    _isCompleted = true;
    _isError = false;
    notifyListeners();
  }

  /// Marks the dialog with an error state.
  void error({required String title, String? message}) {
    this.title = title;
    _errorMessage = message;
    _isError = true;
    _isCompleted = false;
    notifyListeners();
  }

  /// Dismisses this dialog safely via Navigator or GetX.
  void close([BuildContext? context]) {
    if (context != null &&
        Navigator.of(context, rootNavigator: true).canPop()) {
      Navigator.of(context, rootNavigator: true).pop();
      return;
    }
    if (Get.isDialogOpen == true) {
      Get.back();
    }
  }
}

/// A modern, reusable animated progress indicator dialog designed for desktop apps.
/// Styled 100% consistently with DuTalk's dark & light design system.
class AppProgressDialog extends StatefulWidget {
  final AppProgressDialogController controller;

  const AppProgressDialog({super.key, required this.controller});

  /// Displays the progress dialog, runs an asynchronous task, and closes when finished.
  static Future<T> show<T>({
    required BuildContext context,
    required Future<T> Function(AppProgressDialogController controller) task,
    String initialTitle = 'Analyzing your session...',
    String? initialMessage,
    List<String> stages = const [],
  }) async {
    final controller = AppProgressDialogController(
      title: initialTitle,
      message: initialMessage,
      stages: stages,
    );

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.55),
      builder: (ctx) => AppProgressDialog(controller: controller),
    );

    try {
      final result = await task(controller);
      if (context.mounted) {
        controller.close(context);
      }
      return result;
    } catch (e) {
      if (context.mounted) {
        controller.close(context);
      }
      rethrow;
    }
  }

  /// Shows the dialog using GetX dialog manager.
  static Future<T> showWithGetX<T>({
    required Future<T> Function(AppProgressDialogController controller) task,
    String initialTitle = 'Analyzing your session...',
    String? initialMessage,
    List<String> stages = const [],
  }) async {
    final controller = AppProgressDialogController(
      title: initialTitle,
      message: initialMessage,
      stages: stages,
    );

    Get.dialog(
      AppProgressDialog(controller: controller),
      barrierDismissible: false,
      barrierColor: Colors.black.withValues(alpha: 0.55),
    );

    try {
      final result = await task(controller);
      if (Get.isDialogOpen == true) {
        Get.back();
      }
      return result;
    } catch (e) {
      if (Get.isDialogOpen == true) {
        Get.back();
      }
      rethrow;
    }
  }

  @override
  State<AppProgressDialog> createState() => _AppProgressDialogState();
}

class _AppProgressDialogState extends State<AppProgressDialog>
    with TickerProviderStateMixin {
  late final AnimationController _rotationController;
  late final AnimationController _pulseController;
  late final Animation<double> _pulseAnimation;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerUpdated);

    _rotationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    if (!_isTestEnv) {
      _rotationController.repeat();
      _pulseController.repeat(reverse: true);
    }
  }

  void _onControllerUpdated() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerUpdated);
    _rotationController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final controller = widget.controller;

    final primaryText = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;
    final secondaryText = isDark
        ? AppColors.darkTextSecondary
        : AppColors.lightTextSecondary;
    final mutedText = isDark
        ? AppColors.darkTextMuted
        : AppColors.lightTextMuted;
    final dialogBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return PopScope(
      canPop: false,
      child: Center(
        child: Material(
          color: Colors.transparent,
          child: Container(
            width: 420,
            margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            padding: const EdgeInsets.fromLTRB(28, 28, 28, 24),
            decoration: BoxDecoration(
              color: dialogBg,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: borderColor, width: 1.0),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.08),
                  blurRadius: 24,
                  spreadRadius: 1,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // Animated Loading Icon & Harmonized Indicator Ring
                _buildAnimatedIndicator(context, isDark),
                const SizedBox(height: 22),

                // Animated Stage Title
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 260),
                  transitionBuilder: (child, animation) {
                    return FadeTransition(
                      opacity: animation,
                      child: SlideTransition(
                        position: Tween<Offset>(
                          begin: const Offset(0.0, 0.15),
                          end: Offset.zero,
                        ).animate(animation),
                        child: child,
                      ),
                    );
                  },
                  child: Text(
                    controller.title,
                    key: ValueKey<String>(controller.title),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 17.0,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.2,
                      color: controller.isError ? AppColors.error : primaryText,
                    ),
                  ),
                ),

                // Subtitle / Informative description
                if (controller.message != null &&
                    controller.message!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 240),
                    child: Text(
                      controller.message!,
                      key: ValueKey<String>(controller.message!),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.0,
                        height: 1.45,
                        color: secondaryText,
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 20),

                // Smooth Progress Bar & Progress Percentage
                _buildProgressBar(context, isDark, primaryText, mutedText),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedIndicator(BuildContext context, bool isDark) {
    final controller = widget.controller;
    final accentPrimary = isDark ? AppColors.primaryLight : AppColors.primary;

    if (controller.isCompleted) {
      return Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: isDark
              ? AppColors.darkActiveItemBg
              : AppColors.lightActiveItemBg,
          shape: BoxShape.circle,
          border: Border.all(
            color: accentPrimary.withValues(alpha: 0.4),
            width: 2,
          ),
        ),
        child: Icon(Icons.check_rounded, color: accentPrimary, size: 38),
      );
    }

    if (controller.isError) {
      return Container(
        width: 72,
        height: 72,
        decoration: BoxDecoration(
          color: AppColors.error.withValues(alpha: 0.12),
          shape: BoxShape.circle,
          border: Border.all(
            color: AppColors.error.withValues(alpha: 0.45),
            width: 2,
          ),
        ),
        child: const Icon(
          Icons.error_outline_rounded,
          color: AppColors.error,
          size: 38,
        ),
      );
    }

    return SizedBox(
      width: 76,
      height: 76,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Outer Rotating Sweep Ring using Theme Colors
          AnimatedBuilder(
            animation: _rotationController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _rotationController.value * 2 * math.pi,
                child: CustomPaint(
                  size: const Size(76, 76),
                  painter: _GlowArcPainter(
                    primaryColor: accentPrimary,
                    isDark: isDark,
                  ),
                ),
              );
            },
          ),

          // Inner Pulsing Center Badge
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              final scale = _isTestEnv ? 1.0 : _pulseAnimation.value;
              return Transform.scale(
                scale: scale,
                child: Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.darkCard : AppColors.lightCard,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isDark
                          ? AppColors.darkBorder
                          : AppColors.lightBorder,
                      width: 1.5,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.25 : 0.05,
                        ),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.auto_awesome_rounded,
                    color: accentPrimary,
                    size: 24,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildProgressBar(
    BuildContext context,
    bool isDark,
    Color primaryText,
    Color mutedText,
  ) {
    final controller = widget.controller;
    final currentProgress = controller.progress;
    final trackBg = isDark
        ? AppColors.darkActiveItemBg
        : AppColors.lightActiveItemBg;
    final progressColor = isDark ? AppColors.primaryLight : AppColors.primary;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Progress Track & Bar
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
          child: Container(
            height: 6,
            color: trackBg,
            child: currentProgress == null
                ? LinearProgressIndicator(
                    valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                    backgroundColor: trackBg,
                  )
                : TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0.0, end: currentProgress),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) {
                      return FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: value.clamp(0.0, 1.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: progressColor,
                            borderRadius: BorderRadius.circular(
                              AppSpacing.radiusFull,
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ),
        const SizedBox(height: 8),

        // Progress Details: Stage step on left, percentage on right
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            if (controller.stages.isNotEmpty)
              Text(
                'Stage ${math.min(controller.currentStageIndex + 1, controller.stages.length)} of ${controller.stages.length}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: mutedText,
                ),
              )
            else
              const SizedBox.shrink(),
            if (currentProgress != null)
              Text(
                '${(currentProgress * 100).toInt()}%',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: primaryText,
                ),
              )
            else
              Text(
                'Working...',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: mutedText,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Custom painter that draws an elegant tapered circular arc for the loading spinner,
/// strictly utilizing DuTalk's theme palette.
class _GlowArcPainter extends CustomPainter {
  final Color primaryColor;
  final bool isDark;

  const _GlowArcPainter({required this.primaryColor, required this.isDark});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 8) / 2;

    // Track arc using standard theme border color
    final trackColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final trackPaint = Paint()
      ..color = trackColor.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawCircle(center, radius, trackPaint);

    // Dynamic gradient arc using app theme palette
    final rect = Rect.fromCircle(center: center, radius: radius);
    final gradient = SweepGradient(
      colors: [
        primaryColor.withValues(alpha: 0.05),
        primaryColor.withValues(alpha: 0.55),
        primaryColor,
      ],
      stops: const [0.0, 0.65, 1.0],
      startAngle: 0.0,
      endAngle: math.pi * 1.5,
    );

    final arcPaint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.5;

    canvas.drawArc(rect, 0.0, math.pi * 1.45, false, arcPaint);
  }

  @override
  bool shouldRepaint(covariant _GlowArcPainter oldDelegate) {
    return oldDelegate.primaryColor != primaryColor ||
        oldDelegate.isDark != isDark;
  }
}
