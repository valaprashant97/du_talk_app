import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../controllers/progress_controller.dart';
import '../widgets/practice_overview_section.dart';
import '../widgets/progress_header.dart';
import '../widgets/recent_feedback_section.dart';

class ProgressView extends StatelessWidget {
  const ProgressView({super.key});

  ProgressController get controller => Get.isRegistered<ProgressController>()
      ? Get.find<ProgressController>()
      : Get.put(ProgressController());

  @override
  Widget build(BuildContext context) {
    final scrollController = ScrollController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Scrollbar(
        controller: scrollController,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl,
            vertical: AppSpacing.xl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Header with Title, Subtitle, and Time-Period Selector
                  const ProgressHeader(),

                  AppSpacing.h24,
                  Divider(height: 1, thickness: 1, color: dividerColor),
                  AppSpacing.h24,

                  // 2. Practice Overview: 4 Responsive Statistic Cards
                  const PracticeOverviewSection(),

                  AppSpacing.h24,
                  Divider(height: 1, thickness: 1, color: dividerColor),
                  AppSpacing.h24,

                  // 3. Recent Feedback: Filter Tabs & Feedback Cards / Empty State
                  const RecentFeedbackSection(),

                  AppSpacing.h32,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
