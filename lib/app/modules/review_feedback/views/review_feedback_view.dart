import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/enums/practice_enums.dart';
import '../../home/widgets/desktop_sidebar.dart';
import '../controllers/review_feedback_controller.dart';

class ReviewFeedbackView extends GetView<ReviewFeedbackController> {
  const ReviewFeedbackView({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bgColor = isDark ? AppColors.darkBackground : AppColors.lightBackground;
    final cardBg = isDark ? AppColors.darkCard : Colors.white;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryTextColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Scaffold(
      backgroundColor: bgColor,
      body: Row(
        children: [
          const DesktopSidebar(),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 1050;
                final isMedium = constraints.maxWidth >= 720;

                return SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: isMedium ? AppSpacing.xxl : AppSpacing.lg,
                    vertical: AppSpacing.xl,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1180),
                      child: Obx(() {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 1. Header Section
                            _buildHeader(
                              isDark,
                              isMedium,
                              primaryTextColor,
                              secondaryTextColor,
                              borderColor,
                            ),

                            AppSpacing.h16,

                            // Session Timing Banner (Start Time, End Time, Duration)
                            _buildSessionTimingBanner(
                              isDark,
                              cardBg,
                              borderColor,
                              primaryTextColor,
                              secondaryTextColor,
                            ),

                            AppSpacing.h20,

                            // 2. Overall Score Card
                            _buildOverallScoreCard(
                              isDark,
                              isWide,
                              cardBg,
                              borderColor,
                              primaryTextColor,
                              secondaryTextColor,
                            ),

                            AppSpacing.h32,

                            // 3. Performance Breakdown Section
                            _buildSectionHeader(
                              title: 'Performance Breakdown',
                              subtitle: controller.currentModule.value == PracticeModule.mockInterview
                                  ? 'Detailed evaluation of your interview responses across 10 core competencies.'
                                  : 'Comprehensive analysis of your spoken English proficiency across 10 key metrics.',
                              primaryTextColor: primaryTextColor,
                              secondaryTextColor: secondaryTextColor,
                            ),

                            AppSpacing.h16,

                            // Metrics Grid
                            _buildMetricsGrid(
                              isDark,
                              isMedium,
                              cardBg,
                              borderColor,
                              primaryTextColor,
                              secondaryTextColor,
                            ),

                            AppSpacing.h32,

                            // 4. Insights Section (Strengths, Areas to Improve, Tips)
                            _buildSectionHeader(
                              title: 'Performance Insights & Guidance',
                              subtitle:
                                  'Actionable observations to help you refine your performance for subsequent sessions.',
                              primaryTextColor: primaryTextColor,
                              secondaryTextColor: secondaryTextColor,
                            ),

                            AppSpacing.h16,

                            _buildInsightsSection(
                              isDark,
                              isWide,
                              cardBg,
                              borderColor,
                              primaryTextColor,
                              secondaryTextColor,
                            ),

                            AppSpacing.h32,

                            // 5. Bottom Navigation Actions
                            _buildBottomActionBar(
                              isDark,
                              primaryTextColor,
                              borderColor,
                            ),

                            AppSpacing.h16,
                          ],
                        );
                      }),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // --- HEADER SECTION ---
  Widget _buildHeader(
    bool isDark,
    bool isMedium,
    Color primaryTextColor,
    Color secondaryTextColor,
    Color borderColor,
  ) {
    final module = controller.currentModule.value;
    final isInterview = module == PracticeModule.mockInterview;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                runSpacing: 6,
                children: [
                  Text(
                    'Review & Feedback',
                    style: TextStyle(
                      fontSize: isMedium ? 26 : 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                      color: primaryTextColor,
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF1E2433) : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                      border: Border.all(color: borderColor),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isInterview ? Icons.business_center_rounded : Icons.translate_rounded,
                          size: 13,
                          color: isDark ? AppColors.darkTextPrimary : AppColors.primary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          module.title,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? AppColors.darkTextPrimary : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                controller.sessionSubtitle.value,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: secondaryTextColor,
                ),
              ),
            ],
          ),
        ),
        if (isMedium) ...[
          const SizedBox(width: 16),
          _buildActionButtons(isDark, primaryTextColor, borderColor),
        ],
      ],
    );
  }

  // --- TOP ACTION BUTTONS ---
  Widget _buildActionButtons(
    bool isDark,
    Color primaryTextColor,
    Color borderColor,
  ) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton.icon(
          onPressed: controller.backToHome,
          icon: const Icon(Icons.home_outlined, size: 16),
          label: const Text('Back to Home'),
          style: OutlinedButton.styleFrom(
            foregroundColor: primaryTextColor,
            side: BorderSide(color: borderColor),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            ),
          ),
        ),
        const SizedBox(width: 10),
        ElevatedButton.icon(
          onPressed: controller.viewSessionChat,
          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 16),
          label: const Text('View Session/Chat'),
          style: ElevatedButton.styleFrom(
            backgroundColor: isDark ? const Color(0xFF222736) : AppColors.primary,
            foregroundColor: isDark ? AppColors.darkTextPrimary : Colors.white,
            elevation: 0,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              side: BorderSide(
                color: isDark ? const Color(0xFF333B50) : const Color(0xFF384054),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // --- SESSION TIMING BANNER (START, END & DURATION) ---
  Widget _buildSessionTimingBanner(
    bool isDark,
    Color cardBg,
    Color borderColor,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF161A24) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 20,
        runSpacing: 10,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  size: 16,
                  color: AppColors.success,
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'SESSION START',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    controller.formattedStartTime,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: primaryTextColor,
                    ),
                  ),
                ],
              ),
            ],
          ),

          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.error.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.stop_rounded,
                  size: 16,
                  color: AppColors.error,
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'SESSION END',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    controller.formattedEndTime,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: primaryTextColor,
                    ),
                  ),
                ],
              ),
            ],
          ),

          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: (isDark ? AppColors.primaryLight : AppColors.primary).withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.timer_outlined,
                  size: 16,
                  color: isDark ? AppColors.primaryLight : AppColors.primary,
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'TOTAL DURATION',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                      color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    controller.formattedDuration,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppColors.primaryLight : AppColors.primary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // --- OVERALL SCORE CARD ---
  Widget _buildOverallScoreCard(
    bool isDark,
    bool isWide,
    Color cardBg,
    Color borderColor,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    final score = controller.overallScore.value;
    final scoreColor = controller.getScoreColor(score, isDark);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.xl),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: isWide
          ? Row(
              children: [
                _buildScoreCircle(score, scoreColor, isDark),
                AppSpacing.w24,
                Expanded(
                  child: _buildScoreDetails(
                    primaryTextColor,
                    secondaryTextColor,
                    scoreColor,
                    isDark,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _buildScoreCircle(score, scoreColor, isDark),
                    AppSpacing.w20,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: scoreColor.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                              border: Border.all(color: scoreColor.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              controller.overallGrade.value,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: scoreColor,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            controller.sessionRoleOrTopic.value,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: primaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                AppSpacing.h16,
                Text(
                  controller.performanceSummary.value,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.5,
                    color: secondaryTextColor,
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildScoreCircle(int score, Color scoreColor, bool isDark) {
    return Container(
      width: 110,
      height: 110,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: scoreColor.withValues(alpha: 0.08),
        border: Border.all(color: scoreColor.withValues(alpha: 0.35), width: 3),
      ),
      child: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '$score',
              style: TextStyle(
                fontSize: 34,
                fontWeight: FontWeight.w900,
                color: scoreColor,
                height: 1.0,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'OVERALL',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.8,
                color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScoreDetails(
    Color primaryTextColor,
    Color secondaryTextColor,
    Color scoreColor,
    bool isDark,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: scoreColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                border: Border.all(color: scoreColor.withValues(alpha: 0.3)),
              ),
              child: Text(
                controller.overallGrade.value,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: scoreColor,
                ),
              ),
            ),
            AppSpacing.w12,
            Text(
              controller.sessionRoleOrTopic.value,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: primaryTextColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          controller.performanceSummary.value,
          style: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: secondaryTextColor,
          ),
        ),
      ],
    );
  }

  // --- SECTION HEADER ---
  Widget _buildSectionHeader({
    required String title,
    required String subtitle,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
            color: primaryTextColor,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 12.5,
            color: secondaryTextColor,
          ),
        ),
      ],
    );
  }

  // --- METRICS GRID (10 MODULE-SPECIFIC METRICS) ---
  Widget _buildMetricsGrid(
    bool isDark,
    bool isMedium,
    Color cardBg,
    Color borderColor,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    final items = controller.metrics;

    return LayoutBuilder(
      builder: (context, constraints) {
        final crossAxisCount = constraints.maxWidth >= 840 ? 2 : 1;

        return GridView.builder(
          physics: const NeverScrollableScrollPhysics(),
          shrinkWrap: true,
          itemCount: items.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            mainAxisSpacing: 12,
            crossAxisSpacing: 14,
            mainAxisExtent: 82,
          ),
          itemBuilder: (context, index) {
            final metric = items[index];
            final scoreColor = controller.getScoreColor(metric.score, isDark);

            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Icon(
                        metric.icon,
                        size: 17,
                        color: scoreColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          metric.title,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: primaryTextColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: scoreColor.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                        ),
                        child: Text(
                          metric.status,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: scoreColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${metric.score}%',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: primaryTextColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                    child: LinearProgressIndicator(
                      value: metric.score / 100.0,
                      minHeight: 5,
                      backgroundColor: isDark
                          ? const Color(0xFF222736)
                          : const Color(0xFFE2E8F0),
                      valueColor: AlwaysStoppedAnimation<Color>(scoreColor),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  // --- INSIGHTS SECTION (KEY STRENGTHS, AREAS TO IMPROVE, IMPROVEMENT TIPS) ---
  Widget _buildInsightsSection(
    bool isDark,
    bool isWide,
    Color cardBg,
    Color borderColor,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    final strengthsCard = _buildInsightCard(
      title: 'Key Strengths',
      icon: Icons.check_circle_rounded,
      accentColor: AppColors.success,
      items: controller.keyStrengths,
      isDark: isDark,
      cardBg: cardBg,
      borderColor: borderColor,
      primaryTextColor: primaryTextColor,
      secondaryTextColor: secondaryTextColor,
    );

    final areasCard = _buildInsightCard(
      title: 'Areas to Improve',
      icon: Icons.trending_up_rounded,
      accentColor: AppColors.warning,
      items: controller.areasToImprove,
      isDark: isDark,
      cardBg: cardBg,
      borderColor: borderColor,
      primaryTextColor: primaryTextColor,
      secondaryTextColor: secondaryTextColor,
    );

    final tipsCard = _buildInsightCard(
      title: 'Improvement Tips',
      icon: Icons.lightbulb_outline_rounded,
      accentColor: isDark ? AppColors.primaryLight : AppColors.primary,
      items: controller.improvementTips,
      isDark: isDark,
      cardBg: cardBg,
      borderColor: borderColor,
      primaryTextColor: primaryTextColor,
      secondaryTextColor: secondaryTextColor,
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: strengthsCard),
          AppSpacing.w16,
          Expanded(child: areasCard),
          AppSpacing.w16,
          Expanded(child: tipsCard),
        ],
      );
    }

    return Column(
      children: [
        strengthsCard,
        AppSpacing.h16,
        areasCard,
        AppSpacing.h16,
        tipsCard,
      ],
    );
  }

  Widget _buildInsightCard({
    required String title,
    required IconData icon,
    required Color accentColor,
    required List<String> items,
    required bool isDark,
    required Color cardBg,
    required Color borderColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        border: Border.all(color: borderColor),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                ),
                child: Icon(
                  icon,
                  size: 18,
                  color: accentColor,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: primaryTextColor,
                ),
              ),
            ],
          ),
          AppSpacing.h16,
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      width: 5,
                      height: 5,
                      decoration: BoxDecoration(
                        color: accentColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.45,
                        color: secondaryTextColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // --- BOTTOM ACTION BAR ---
  Widget _buildBottomActionBar(
    bool isDark,
    Color primaryTextColor,
    Color borderColor,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      alignment: Alignment.center,
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 14,
        runSpacing: 10,
        children: [
          OutlinedButton.icon(
            onPressed: controller.backToHome,
            icon: const Icon(Icons.home_outlined, size: 17),
            label: const Text('Back to Home'),
            style: OutlinedButton.styleFrom(
              foregroundColor: primaryTextColor,
              side: BorderSide(color: borderColor),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              ),
            ),
          ),
          ElevatedButton.icon(
            onPressed: controller.viewSessionChat,
            icon: const Icon(Icons.chat_bubble_outline_rounded, size: 17),
            label: const Text('View Session/Chat'),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark ? const Color(0xFF222736) : AppColors.primary,
              foregroundColor: isDark ? AppColors.darkTextPrimary : Colors.white,
              elevation: 0,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                side: BorderSide(
                  color: isDark ? const Color(0xFF333B50) : const Color(0xFF384054),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
