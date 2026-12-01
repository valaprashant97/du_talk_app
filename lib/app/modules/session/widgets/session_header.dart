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
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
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

    final bgColor = widget.isSelected
        ? (isDark ? AppColors.darkActiveItemBg : AppColors.lightActiveItemBg)
        : (_isHovered
            ? (isDark ? AppColors.darkHover : AppColors.lightHover)
            : Colors.transparent);

    final borderColor = widget.isSelected
        ? (isDark ? AppColors.darkBorderSelected : AppColors.lightBorderSelected)
        : Colors.transparent;

    final textColor = widget.isSelected || _isHovered
        ? (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary)
        : (isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Tooltip(
          message: widget.module.description,
          waitDuration: const Duration(milliseconds: 500),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeInOut,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(color: borderColor, width: 1),
            ),
            child: Text(
              widget.module.title,
              style: AppTypography.cardTitle.copyWith(
                fontSize: 13,
                fontWeight:
                    widget.isSelected ? FontWeight.w700 : FontWeight.w500,
                color: textColor,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
