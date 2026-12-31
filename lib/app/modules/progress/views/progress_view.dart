import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../controllers/progress_controller.dart';
import '../widgets/practice_overview_section.dart';
import '../widgets/progress_header.dart';
import '../widgets/recent_feedback_section.dart';

class ProgressView extends StatefulWidget {
  const ProgressView({super.key});

  @override
  State<ProgressView> createState() => _ProgressViewState();
}

class _ProgressViewState extends State<ProgressView> {
  final ScrollController _scrollController = ScrollController();

  ProgressController get controller => Get.isRegistered<ProgressController>()
      ? Get.find<ProgressController>()
      : Get.put(ProgressController());

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dividerColor = AppColors.border(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < AppSpacing.compactBreakpoint;
          final padding = isCompact
              ? AppSpacing.pagePaddingCompact
              : AppSpacing.pagePaddingDesktop;

          return Scrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.all(padding),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.contentMaxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ProgressHeader(),
                      AppSpacing.h24,
                      Divider(height: 1, thickness: 1, color: dividerColor),
                      AppSpacing.h24,
                      const PracticeOverviewSection(),
                      AppSpacing.h24,
                      const RecentFeedbackSection(),
                      AppSpacing.h32,
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
