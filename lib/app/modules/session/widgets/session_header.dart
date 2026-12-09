import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../../../data/enums/practice_enums.dart';

class SessionHeader extends StatelessWidget {
  final PracticeModule selectedModule;
  final ValueChanged<PracticeModule> onSelectModule;

  const SessionHeader({
    super.key,
    required this.selectedModule,
    required this.onSelectModule,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    final titleSection = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 6,
          children: [
            Text(
              'Start Practice Session',
              style: AppTypography.settingsHeaderTitle.copyWith(
                color: primaryTextColor,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: isDark ? AppColors.darkCard : AppColors.lightCard,
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                border: Border.all(
                  color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_awesome_rounded,
                    size: 13,
                    color: primaryTextColor,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'AI Coach',
                    style: AppTypography.badgeText.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: primaryTextColor,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Choose your practice mode and personalize your AI learning session.',
          style: AppTypography.settingsHeaderSubtitle.copyWith(
            color: secondaryTextColor,
          ),
        ),
      ],
    );

    final modeSwitcher = _HeaderModeSwitcher(
      selectedModule: selectedModule,
      onSelectModule: onSelectModule,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 760) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              titleSection,
              AppSpacing.h16,
              modeSwitcher,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(child: titleSection),
            AppSpacing.w20,
            modeSwitcher,
          ],
        );
      },
    );
  }
}

class _HeaderModeSwitcher extends StatelessWidget {
  final PracticeModule selectedModule;
  final ValueChanged<PracticeModule> onSelectModule;

  const _HeaderModeSwitcher({
    required this.selectedModule,
    required this.onSelectModule,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkCard : AppColors.lightCard,
        borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
        border: Border.all(
          color: isDark ? AppColors.darkBorder : AppColors.lightBorder,
        ),
      ),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final module in PracticeModule.values)
            _ModeSegment(
              module: module,
              isSelected: selectedModule == module,
              onTap: () => onSelectModule(module),
            ),
        ],
      ),
    );
  }
}

class _ModeSegment extends StatefulWidget {
  final PracticeModule module;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeSegment({
    required this.module,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_ModeSegment> createState() => _ModeSegmentState();
}

class _ModeSegmentState extends State<_ModeSegment> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isSelected = widget.isSelected;

    final selectedBg =
        isDark ? AppColors.darkActiveItemBg : AppColors.primary;
    final hoverBg =
        isDark ? AppColors.darkHover : AppColors.lightActiveItemBg;

    final selectedTextColor =
        isDark ? AppColors.darkTextPrimary : Colors.white;
    final idleTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: Tooltip(
          message: widget.module.description,
          waitDuration: const Duration(milliseconds: 500),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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
                        color:
                            Colors.black.withValues(alpha: isDark ? 0.3 : 0.08),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ]
                  : null,
            ),
            child: Text(
              widget.module.title,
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
          ),
        ),
      ),
    );
  }
}
