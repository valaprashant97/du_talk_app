import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../../../data/enums/practice_enums.dart';

class VoiceGenderCard extends StatefulWidget {
  final CoachVoiceGender gender;
  final bool isSelected;
  final VoidCallback onTap;
  final String name;
  final String persona;
  final String? toneTag;
  final IconData? icon;
  final String? svgAsset;

  const VoiceGenderCard({
    super.key,
    required this.gender,
    required this.isSelected,
    required this.onTap,
    required this.name,
    required this.persona,
    this.toneTag,
    this.icon,
    this.svgAsset,
  });

  @override
  State<VoiceGenderCard> createState() => _VoiceGenderCardState();
}

class _VoiceGenderCardState extends State<VoiceGenderCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final baseBorderColor =
        isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final cardBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final hoverBg = isDark ? AppColors.darkHover : AppColors.lightHover;

    final selectedAccent =
        isDark ? AppColors.darkBorderSelected : AppColors.lightBorderSelected;
    final hoverBorderColor =
        isDark ? AppColors.darkBorderHover : AppColors.lightBorderHover;

    final borderColor = widget.isSelected
        ? selectedAccent
        : (_isHovered
            ? hoverBorderColor
            : baseBorderColor);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: widget.isSelected
                ? (isDark
                    ? AppColors.darkActiveItemBg
                    : AppColors.lightActiveItemBg)
                : (_isHovered ? hoverBg : cardBg),
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: borderColor,
              width: widget.isSelected ? 1.5 : 1,
            ),
            boxShadow: widget.isSelected
                ? [
                    BoxShadow(
                      color: selectedAccent.withValues(alpha: isDark ? 0.15 : 0.2),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              if (widget.svgAsset != null) ...[
                SvgPicture.asset(
                  widget.svgAsset!,
                  width: 36,
                  height: 36,
                  fit: BoxFit.contain,
                  colorFilter: ColorFilter.mode(
                    widget.isSelected
                        ? selectedAccent
                        : (isDark
                            ? AppColors.darkTextSecondary
                            : AppColors.lightTextSecondary),
                    BlendMode.srcIn,
                  ),
                ),
                AppSpacing.w16,
              ] else if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: 26,
                  color: widget.isSelected
                      ? selectedAccent
                      : (isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary),
                ),
                AppSpacing.w16,
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.toneTag != null && widget.toneTag!.isNotEmpty)
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: AppSpacing.sm,
                        runSpacing: 4,
                        children: [
                          Text(
                            widget.name,
                            style: AppTypography.cardTitle.copyWith(
                              color: widget.isSelected
                                  ? (isDark
                                      ? AppColors.darkTextPrimary
                                      : AppColors.lightTextPrimary)
                                  : (isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lightTextSecondary),
                              fontWeight: widget.isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.sm,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: widget.isSelected
                                  ? selectedAccent.withValues(alpha: 0.15)
                                  : (isDark
                                      ? AppColors.darkSurface
                                      : AppColors.lightSurface),
                              borderRadius:
                                  BorderRadius.circular(AppSpacing.radiusXs),
                              border: Border.all(
                                color: widget.isSelected
                                    ? selectedAccent.withValues(alpha: 0.3)
                                    : baseBorderColor,
                                width: 0.5,
                              ),
                            ),
                            child: Text(
                              widget.toneTag!,
                              style: AppTypography.badgeText.copyWith(
                                fontSize: 10,
                                color: widget.isSelected
                                    ? (isDark
                                        ? AppColors.primaryLight
                                        : AppColors.primaryDark)
                                    : (isDark
                                        ? AppColors.darkTextMuted
                                        : AppColors.lightTextMuted),
                              ),
                            ),
                          ),
                        ],
                      )
                    else
                      Text(
                        widget.name,
                        style: AppTypography.cardTitle.copyWith(
                          color: widget.isSelected
                              ? (isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.lightTextPrimary)
                              : (isDark
                                  ? AppColors.darkTextSecondary
                                  : AppColors.lightTextSecondary),
                          fontWeight: widget.isSelected
                              ? FontWeight.w700
                              : FontWeight.w600,
                        ),
                      ),
                    const SizedBox(height: 3),
                    Text(
                      widget.persona,
                      style: AppTypography.cardSubtitle.copyWith(
                        color: isDark
                            ? AppColors.darkTextMuted
                            : AppColors.lightTextMuted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
