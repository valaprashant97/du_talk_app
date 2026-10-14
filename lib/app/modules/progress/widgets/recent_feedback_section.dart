import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../controllers/progress_controller.dart';
import '../models/progress_models.dart';
import 'empty_progress_state.dart';
import 'feedback_card.dart';

class RecentFeedbackSection extends GetView<ProgressController> {
  const RecentFeedbackSection({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section Header + Filter Tabs
        LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 720;

            final titleColumn = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Recent Feedback',
                  style: AppTypography.sectionTitle.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: primaryTextColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Review your latest English conversation and interview performance.',
                  style: AppTypography.settingsHeaderSubtitle.copyWith(
                    color: secondaryTextColor,
                  ),
                ),
              ],
            );

            final filterTabs = _buildFilterTabs(isDark);

            if (isCompact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  titleColumn,
                  AppSpacing.h16,
                  filterTabs,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: titleColumn),
                AppSpacing.w16,
                filterTabs,
              ],
            );
          },
        ),

        AppSpacing.h24,
        Divider(
          height: 1,
          thickness: 1,
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
        AppSpacing.h24,

        // Feedback List or Empty State
        Obx(() {
          final items = controller.filteredFeedbackSessions;

          if (items.isEmpty) {
            final filter = controller.selectedFilter.value;
            final isFiltered = filter != ProgressFeedbackFilter.all;

            return EmptyProgressState(
              onStartPractice: controller.startPractice,
              title: isFiltered
                  ? 'No ${filter.label} sessions yet'
                  : 'No practice sessions yet',
              message: isFiltered
                  ? (filter == ProgressFeedbackFilter.englishConversation
                      ? 'Complete an English session to see AI feedback here.'
                      : 'Complete an interview session to see AI feedback here.')
                  : 'Complete your first English conversation or interview session to see your progress here.',
            );
          }

          return ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: items.length,
            separatorBuilder: (context, index) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final session = items[index];
              return FeedbackCard(
                session: session,
                onTap: () => controller.openSessionReview(session),
              );
            },
          );
        }),
      ],
    );
  }

  Widget _buildFilterTabs(bool isDark) {
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final containerBg = isDark ? AppColors.darkCard : AppColors.lightCard;

    return Obx(() {
      final currentFilter = controller.selectedFilter.value;

      return Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: containerBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          border: Border.all(color: borderColor),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: ProgressFeedbackFilter.values.map((filter) {
              final isSelected = currentFilter == filter;
              final count = switch (filter) {
                ProgressFeedbackFilter.all => controller.allFeedbackCount,
                ProgressFeedbackFilter.englishConversation =>
                  controller.englishConversationCount,
                ProgressFeedbackFilter.mockInterview =>
                  controller.mockInterviewCount,
              };

              return _FilterTabItem(
                filter: filter,
                count: count,
                isSelected: isSelected,
                isDark: isDark,
                onTap: () => controller.setFilter(filter),
              );
            }).toList(),
          ),
        ),
      );
    });
  }
}

class _FilterTabItem extends StatefulWidget {
  final ProgressFeedbackFilter filter;
  final int count;
  final bool isSelected;
  final bool isDark;
  final VoidCallback onTap;

  const _FilterTabItem({
    required this.filter,
    required this.count,
    required this.isSelected,
    required this.isDark,
    required this.onTap,
  });

  @override
  State<_FilterTabItem> createState() => _FilterTabItemState();
}

class _FilterTabItemState extends State<_FilterTabItem> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final isSelected = widget.isSelected;

    final selectedBg =
        isDark ? AppColors.darkActiveItemBg : AppColors.primary;
    final hoverBg =
        isDark ? AppColors.darkHover : AppColors.lightActiveItemBg;

    final selectedTextColor =
        isDark ? AppColors.darkTextPrimary : Colors.white;
    final idleTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final countBadgeBg = isSelected
        ? (isDark
            ? AppColors.darkSurface
            : Colors.white.withValues(alpha: 0.2))
        : (isDark ? AppColors.darkCard : AppColors.lightActiveItemBg);

    final countBadgeColor = isSelected
        ? selectedTextColor
        : (isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected
                ? selectedBg
                : (_isHovered ? hoverBg : Colors.transparent),
            borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
            border: isSelected
                ? Border.all(
                    color: isDark
                        ? AppColors.darkBorderSelected.withValues(alpha: 0.45)
                        : AppColors.lightBorderSelected.withValues(alpha: 0.3),
                    width: 1,
                  )
                : Border.all(color: Colors.transparent, width: 1),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                widget.filter.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: isSelected
                      ? selectedTextColor
                      : (_isHovered
                          ? (isDark ? Colors.white : AppColors.lightTextPrimary)
                          : idleTextColor),
                  letterSpacing: -0.1,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                decoration: BoxDecoration(
                  color: countBadgeBg,
                  borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                ),
                child: Text(
                  '${widget.count}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: countBadgeColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
