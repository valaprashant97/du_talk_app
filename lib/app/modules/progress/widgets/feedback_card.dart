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

    final cardBg = isDark
        ? (_isHovered ? const Color(0xFF1E2433) : AppColors.darkCard)
        : (_isHovered ? const Color(0xFFF8FAFC) : Colors.white);

    final borderColor = _isHovered
        ? (isDark ? const Color(0xFF3B475C) : const Color(0xFFCBD5E1))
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

    final moduleBadgeBg = isDark
        ? (isInterview ? const Color(0xFF1B2A4A) : const Color(0xFF17302B))
        : (isInterview ? const Color(0xFFEFF6FF) : const Color(0xFFECFDF5));

    final moduleIconColor = isDark
        ? (isInterview ? const Color(0xFF60A5FA) : const Color(0xFF34D399))
        : (isInterview ? const Color(0xFF2563EB) : const Color(0xFF059669));

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: 14,
          ),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(color: borderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: isDark ? (_isHovered ? 0.3 : 0.15) : (_isHovered ? 0.06 : 0.02),
                ),
                blurRadius: _isHovered ? 8 : 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 1. Module Icon Avatar
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: moduleBadgeBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isDark
                        ? const Color(0xFF2B3244)
                        : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Icon(
                  isInterview
                      ? Icons.business_center_rounded
                      : Icons.forum_rounded,
                  size: 20,
                  color: moduleIconColor,
                ),
              ),

              const SizedBox(width: 14),

              // 2. Title & Session Metadata
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      session.title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: primaryTextColor,
                        letterSpacing: -0.2,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        // Module chip label
                        Text(
                          isInterview ? 'Interview' : 'English Conversation',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: moduleIconColor,
                          ),
                        ),
                        Text(
                          '  •  ',
                          style: TextStyle(
                            fontSize: 12,
                            color: mutedTextColor,
                          ),
                        ),
                        // Relative date
                        Flexible(
                          child: Text(
                            session.formattedRelativeDate,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: secondaryTextColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (session.duration.inSeconds > 0) ...[
                          Text(
                            '  •  ',
                            style: TextStyle(
                              fontSize: 12,
                              color: mutedTextColor,
                            ),
                          ),
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: mutedTextColor,
                          ),
                          const SizedBox(width: 3),
                          Text(
                            session.formattedDuration,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w400,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              // 3. Score Badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: scoreBg,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                  border: Border.all(
                    color: scoreColor.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.star_rounded,
                      size: 14,
                      color: scoreColor,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      session.formattedScore,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: scoreColor,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 12),

              // 4. Trailing Chevron / Arrow indicating navigability
              AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                transform: Matrix4.translationValues(_isHovered ? 2 : 0, 0, 0),
                child: Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 14,
                  color: _isHovered ? primaryTextColor : mutedTextColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
