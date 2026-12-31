import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../../../core/utils/date_time_utils.dart';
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
                  padding: EdgeInsets.all(
                    isMedium
                        ? AppSpacing.pagePaddingDesktop
                        : AppSpacing.pagePaddingCompact,
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        maxWidth: AppSpacing.contentMaxWidth,
                      ),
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

                            AppSpacing.h24,
                            Divider(height: 1, thickness: 1, color: borderColor),
                            AppSpacing.h24,

                            // 2. Overall Score Card
                            _buildOverallScoreCard(
                              isDark,
                              isMedium,
                              cardBg,
                              borderColor,
                              primaryTextColor,
                              secondaryTextColor,
                            ),

                            AppSpacing.h24,

                            // Metrics Grid
                            _buildMetricsGrid(
                              isDark,
                              isMedium,
                              cardBg,
                              borderColor,
                              primaryTextColor,
                              secondaryTextColor,
                            ),

                            AppSpacing.h24,

                            // Insights Section (Strengths, Areas to Improve, Tips)
                            _buildInsightsSection(
                              isDark,
                              isWide,
                              cardBg,
                              borderColor,
                              primaryTextColor,
                              secondaryTextColor,
                            ),

                            if (controller.skillAssessments.isNotEmpty ||
                                controller.strongAnswers.isNotEmpty ||
                                controller.weakAnswerUpgrades.isNotEmpty) ...[
                              AppSpacing.h24,
                              _buildDetailedBreakdownSection(
                                isDark,
                                cardBg,
                                borderColor,
                                primaryTextColor,
                                secondaryTextColor,
                              ),
                            ],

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
    return isMedium
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Review & Feedback',
                      style: AppTypography.settingsHeaderTitle.copyWith(
                        color: primaryTextColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Comprehensive text-based evaluation of your practice performance and key metrics.',
                      style: AppTypography.settingsHeaderSubtitle.copyWith(
                        color: secondaryTextColor,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              _buildActionButtons(
                isDark,
                isMedium,
                primaryTextColor,
                borderColor,
              ),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Review & Feedback',
                style: AppTypography.settingsHeaderTitle.copyWith(
                  color: primaryTextColor,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Comprehensive text-based evaluation of your practice performance and key metrics.',
                style: AppTypography.settingsHeaderSubtitle.copyWith(
                  color: secondaryTextColor,
                ),
              ),
              const SizedBox(height: 12),
              _buildActionButtons(
                isDark,
                isMedium,
                primaryTextColor,
                borderColor,
              ),
            ],
          );
  }

  // --- TOP ACTION BUTTONS ---
  Widget _buildActionButtons(
    bool isDark,
    bool isMedium,
    Color primaryTextColor,
    Color borderColor,
  ) {
    final outlinedStyle = OutlinedButton.styleFrom(
      foregroundColor: primaryTextColor,
      side: BorderSide(color: borderColor),
      minimumSize: const Size(0, 40),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
      ),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: isMedium ? 356 : 420),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: controller.backToHome,
                  style: outlinedStyle,
                  child: const Text(
                    'Back to Home',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Obx(() {
                  final isEnabled = controller.canContinueSession.value;
                  return Tooltip(
                    message: isEnabled
                        ? 'Continue active session'
                        : 'Available only immediately after ending an active session',
                    child: ElevatedButton(
                      onPressed: isEnabled ? controller.viewSessionChat : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark
                            ? AppColors.darkActiveItemBg
                            : AppColors.lightActiveItemBg,
                        foregroundColor: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                        disabledBackgroundColor: isDark
                            ? AppColors.darkCard.withValues(alpha: 0.6)
                            : AppColors.lightBorder,
                        disabledForegroundColor: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                        elevation: 0,
                        minimumSize: const Size(0, 40),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                          side: BorderSide(
                            color: isEnabled
                                ? (isDark
                                    ? AppColors.darkBorder
                                    : AppColors.lightBorderSelected
                                        .withValues(alpha: 0.35))
                                : borderColor.withValues(alpha: 0.45),
                          ),
                        ),
                      ),
                      child: const Text(
                        'Remaining Session',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Obx(() {
                  final exporting = controller.isExportingPdf.value;
                  return OutlinedButton.icon(
                    onPressed: exporting ? null : controller.downloadPdfReport,
                    icon: exporting
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: primaryTextColor,
                            ),
                          )
                        : const Icon(Icons.download_rounded, size: 16),
                    label: Text(
                      exporting ? 'Generating...' : 'Download PDF',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: outlinedStyle,
                  );
                }),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Obx(() {
                  final sharing = controller.isSharingReport.value;
                  return OutlinedButton.icon(
                    onPressed: sharing ? null : controller.shareReport,
                    icon: sharing
                        ? SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: primaryTextColor,
                            ),
                          )
                        : const Icon(Icons.share_rounded, size: 16),
                    label: Text(
                      sharing ? 'Preparing...' : 'Share Report',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    style: outlinedStyle,
                  );
                }),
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
    bool isMedium,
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
      child: isMedium
          ? Row(
              children: [
                _buildScoreCircle(score, scoreColor, isDark),
                AppSpacing.w24,
                Expanded(
                  child: _buildScoreDetails(
                    primaryTextColor,
                    secondaryTextColor,
                    scoreColor,
                    borderColor,
                    isDark,
                  ),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildScoreCircle(score, scoreColor, isDark),
                AppSpacing.h16,
                _buildScoreDetails(
                  primaryTextColor,
                  secondaryTextColor,
                  scoreColor,
                  borderColor,
                  isDark,
                ),
              ],
            ),
    );
  }

  Widget _buildScoreBadges(
    Color borderColor,
    bool isDark,
  ) {
    final module = controller.currentModule.value;
    final isInterview = module == PracticeModule.mockInterview;
    final grade = controller.overallGrade.value;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: isDark ? AppColors.darkActiveItemBg : AppColors.lightCard,
            borderRadius: BorderRadius.circular(AppSpacing.radiusChip),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isInterview
                    ? Icons.business_center_rounded
                    : Icons.translate_rounded,
                size: 13,
                color: isDark
                    ? AppColors.darkTextPrimary
                    : AppColors.lightTextPrimary,
              ),
              const SizedBox(width: 6),
              Text(
                module.title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: isDark
                      ? AppColors.darkTextPrimary
                      : AppColors.lightTextPrimary,
                ),
              ),
            ],
          ),
        ),
        if (grade.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.darkActiveItemBg
                  : AppColors.lightActiveItemBg,
              borderRadius: BorderRadius.circular(AppSpacing.radiusChip),
              border: Border.all(color: borderColor),
            ),
            child: Text(
              grade,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark
                    ? AppColors.darkTextSecondary
                    : AppColors.lightTextSecondary,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildScoreCircle(int score, Color scoreColor, bool isDark) {
    final progress = (score / 100).clamp(0.0, 1.0);
    final trackColor = isDark
        ? AppColors.darkActiveItemBg
        : AppColors.lightActiveItemBg;
    final mutedColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return SizedBox(
      width: 116,
      height: 116,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 112,
            height: 112,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 7,
              strokeCap: StrokeCap.round,
              backgroundColor: trackColor,
              valueColor: AlwaysStoppedAnimation<Color>(scoreColor),
            ),
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$score',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                      height: 1.0,
                      letterSpacing: -0.6,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    '/100',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: mutedColor,
                      height: 1.0,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                'OVERALL',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  letterSpacing: 0.6,
                  color: mutedColor,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScoreDetails(
    Color primaryTextColor,
    Color secondaryTextColor,
    Color scoreColor,
    Color borderColor,
    bool isDark,
  ) {
    final sessionDate =
        controller.sessionEndTime.value ?? controller.sessionStartTime.value;
    final mutedColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildScoreBadges(borderColor, isDark),
        AppSpacing.h12,
        Text(
          controller.sessionRoleOrTopic.value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
            color: primaryTextColor,
          ),
        ),
        AppSpacing.h8,
        Wrap(
          spacing: 16,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (sessionDate != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 13,
                    color: mutedColor,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    DateTimeUtils.formatDateTime(sessionDate),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: secondaryTextColor,
                    ),
                  ),
                ],
              ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.timer_outlined,
                  size: 14,
                  color: mutedColor,
                ),
                const SizedBox(width: 6),
                Text(
                  controller.formattedDuration,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    color: secondaryTextColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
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
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: scoreColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${metric.score}/${metric.maxScore}',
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
                      value: metric.progressRatio,
                      minHeight: 5,
                      backgroundColor: isDark
                          ? AppColors.darkActiveItemBg
                          : AppColors.lightActiveItemBg,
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
      icon: Icons.check_outlined,
      accentColor: isDark ? AppColors.primaryLight : AppColors.primary,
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
      accentColor: isDark ? AppColors.primaryLight : AppColors.primary,
      items: controller.areasToImprove,
      isDark: isDark,
      cardBg: cardBg,
      borderColor: borderColor,
      primaryTextColor: primaryTextColor,
      secondaryTextColor: secondaryTextColor,
    );

    final tipsCard = _buildInsightCard(
      title: 'Important Tips',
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

  Widget _buildDetailedBreakdownSection(
    bool isDark,
    Color cardBg,
    Color borderColor,
    Color primaryTextColor,
    Color secondaryTextColor,
  ) {
    final accentColor = isDark ? AppColors.primaryLight : AppColors.primary;
    final skills = controller.skillAssessments;
    final strong = controller.strongAnswers;
    final weak = controller.weakAnswerUpgrades;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (skills.isNotEmpty) ...[
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Selected Skills Assessment',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: primaryTextColor,
                  ),
                ),
                AppSpacing.h12,
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: skills.map((s) {
                    final badgeText = s.assessed
                        ? '${s.skill}: ${s.score ?? 0}% (${s.note})'
                        : '${s.skill}: not assessed';
                    final badgeColor = s.assessed
                        ? AppColors.successFor(isDark)
                        : secondaryTextColor;
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                        border: Border.all(
                          color: badgeColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        badgeText,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: s.assessed ? primaryTextColor : secondaryTextColor,
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          AppSpacing.h16,
        ],
        if (strong.isNotEmpty) ...[
          _buildInsightCard(
            title: 'Strong Answers',
            icon: Icons.verified_outlined,
            accentColor: AppColors.successFor(isDark),
            items: strong,
            isDark: isDark,
            cardBg: cardBg,
            borderColor: borderColor,
            primaryTextColor: primaryTextColor,
            secondaryTextColor: secondaryTextColor,
          ),
          AppSpacing.h16,
        ],
        if (weak.isNotEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              border: Border.all(color: borderColor),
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
                        Icons.auto_fix_high_rounded,
                        size: 18,
                        color: accentColor,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Weak Answers & Better Versions',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: primaryTextColor,
                      ),
                    ),
                  ],
                ),
                AppSpacing.h16,
                ...weak.map(
                  (w) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (w.weakPoint.isNotEmpty)
                          Text(
                            'Needs improvement: ${w.weakPoint}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: primaryTextColor,
                            ),
                          ),
                        if (w.betterVersion.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Better version: ${w.betterVersion}',
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.45,
                              color: AppColors.successFor(isDark),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
