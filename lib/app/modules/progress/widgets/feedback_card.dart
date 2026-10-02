import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/models/chat_session_item.dart';

class FeedbackCard extends StatefulWidget {
  final ChatSessionItem session;
  final VoidCallback onTap;

  const FeedbackCard({
    super.key,
    required this.session,
    required this.onTap,
  });

  @override
  State<FeedbackCard> createState() => _FeedbackCardState();
}

class _FeedbackCardState extends State<FeedbackCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final isInterview = session.module == PracticeModule.mockInterview;
    final score = session.sessionScore;

    final cardBg = isDark ? AppColors.darkCard : Colors.white;
    final borderColor = _isHovered
        ? (isDark ? const Color(0xFF384252) : const Color(0xFFCBD5E1))
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);

    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final mutedTextColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final scoreColor = score >= 85
        ? (isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A))
        : (score >= 75
            ? (isDark ? AppColors.primaryLight : AppColors.primary)
            : (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706)));

    final scoreBg = score >= 85
        ? (isDark ? const Color(0x2216A34A) : const Color(0x1816A34A))
        : (score >= 75
            ? (isDark ? const Color(0xFF222736) : const Color(0xFFE2E8F0))
            : (isDark ? const Color(0x22D97706) : const Color(0x18D97706)));

    final moduleBadgeBg =
        isDark ? const Color(0xFF1E2433) : const Color(0xFFF1F5F9);
    final moduleTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.primary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: isDark ? (_isHovered ? 0.35 : 0.2) : (_isHovered ? 0.08 : 0.03),
                ),
                blurRadius: _isHovered ? 12 : 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Row: Module Badge + Date/Time + Overall Score
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // Module Badge
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color: moduleBadgeBg,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusFull),
                      border: Border.all(
                        color: isDark
                            ? const Color(0xFF2B3244)
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isInterview
                              ? Icons.business_center_rounded
                              : Icons.translate_rounded,
                          size: 13,
                          color: moduleTextColor,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          isInterview ? 'Interview' : 'English Conversation',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: moduleTextColor,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 10),

                  // Date and Time
                  Expanded(
                    child: Text(
                      session.formattedRelativeDate,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                        color: mutedTextColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  // Overall Score Badge
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: scoreBg,
                      borderRadius:
                          BorderRadius.circular(AppSpacing.radiusFull),
                      border: Border.all(
                        color: scoreColor.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 13,
                          color: scoreColor,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          session.formattedScore,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: scoreColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              AppSpacing.h16,

              // 2. Session Title / Topic
              Text(
                session.title,
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: primaryTextColor,
                  letterSpacing: -0.2,
                ),
              ),

              const SizedBox(height: 6),

              // 3. Short AI-generated Feedback Summary
              Text(
                session.sessionSummary,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  color: secondaryTextColor,
                  height: 1.4,
                ),
              ),

              AppSpacing.h16,
              Divider(
                height: 1,
                thickness: 1,
                color: isDark ? const Color(0xFF222736) : const Color(0xFFF1F5F9),
              ),
              AppSpacing.h16,

              // 4. Strengths & Areas to Improve in 2 responsive columns or rows
              LayoutBuilder(
                builder: (context, constraints) {
                  final isWide = constraints.maxWidth >= 600;

                  final strengthsSection = _buildFeedbackList(
                    title: 'Strengths',
                    items: session.sessionStrengths,
                    dotColor: isDark
                        ? const Color(0xFF4ADE80)
                        : const Color(0xFF16A34A),
                    primaryTextColor: primaryTextColor,
                    secondaryTextColor: secondaryTextColor,
                  );

                  final areasSection = _buildFeedbackList(
                    title: 'Areas to Improve',
                    items: session.sessionAreasToImprove,
                    dotColor: isDark
                        ? const Color(0xFFFBBF24)
                        : const Color(0xFFD97706),
                    primaryTextColor: primaryTextColor,
                    secondaryTextColor: secondaryTextColor,
                  );

                  if (isWide) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: strengthsSection),
                        AppSpacing.w24,
                        Expanded(child: areasSection),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      strengthsSection,
                      AppSpacing.h12,
                      areasSection,
                    ],
                  );
                },
              ),

              AppSpacing.h16,

              // 5. Bottom Row: Duration & View Details Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.schedule_rounded,
                        size: 14,
                        color: mutedTextColor,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Duration: ${session.formattedDuration}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: mutedTextColor,
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onTap,
                    icon: Text(
                      'View Details',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.lightTextPrimary,
                      ),
                    ),
                    label: Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: isDark
                          ? AppColors.darkTextPrimary
                          : AppColors.lightTextPrimary,
                    ),
                    style: OutlinedButton.styleFrom(
                      backgroundColor: isDark
                          ? const Color(0xFF1E2433)
                          : const Color(0xFFF8FAFC),
                      side: BorderSide(
                        color: isDark
                            ? const Color(0xFF2B3244)
                            : const Color(0xFFE2E8F0),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeedbackList({
    required String title,
    required List<String> items,
    required Color dotColor,
    required Color primaryTextColor,
    required Color secondaryTextColor,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: primaryTextColor,
            letterSpacing: -0.1,
          ),
        ),
        const SizedBox(height: 6),
        ...items.map(
          (item) => Padding(
            padding: const EdgeInsets.only(bottom: 5),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w400,
                      color: secondaryTextColor,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
