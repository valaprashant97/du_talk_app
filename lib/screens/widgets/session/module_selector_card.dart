import 'package:flutter/material.dart';
import '../../../controllers/session_controller.dart';
import '../../../core/app_colors.dart';
import '../../../core/app_spacing.dart';
import '../../../core/app_typography.dart';

/// Large modern desktop module selector card for DuTalk practice session setup.
class ModuleSelectorCard extends StatefulWidget {
  final PracticeModule module;
  final bool isSelected;
  final VoidCallback onTap;

  const ModuleSelectorCard({
    super.key,
    required this.module,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<ModuleSelectorCard> createState() => _ModuleSelectorCardState();
}

class _ModuleSelectorCardState extends State<ModuleSelectorCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final unselectedBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final unselectedBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    final bgColor = widget.isSelected
        ? (isDark ? AppColors.darkActiveItemBg : AppColors.lightActiveItemBg)
        : (_isHovered
            ? (isDark ? AppColors.darkHover : AppColors.lightHover)
            : unselectedBg);

    final borderColor = widget.isSelected
        ? (isDark ? const Color(0xFF475569) : AppColors.primary)
        : (_isHovered
            ? (isDark ? const Color(0xFF333B50) : const Color(0xFFCBD5E1))
            : unselectedBorder);

    final titleColor = widget.isSelected
        ? (isDark ? Colors.white : AppColors.lightTextPrimary)
        : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary);

    final descColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
            border: Border.all(
              color: borderColor,
              width: widget.isSelected ? 2 : 1,
            ),
            boxShadow: widget.isSelected
                ? [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.35)
                          : AppColors.primary.withValues(alpha: 0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : (_isHovered
                    ? [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.06),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        )
                      ]
                    : [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        )
                      ]),
          ),
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Module Icon Container
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: widget.isSelected
                          ? LinearGradient(
                              colors: isDark
                                  ? const [Color(0xFF2E3547), Color(0xFF1E2332)]
                                  : const [AppColors.primary, AppColors.primaryDark],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      color: widget.isSelected
                          ? null
                          : (isDark ? AppColors.darkCard : AppColors.lightCard),
                      borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                      border: Border.all(
                        color: widget.isSelected
                            ? (isDark ? const Color(0xFF475569) : const Color(0xFF384054))
                            : (isDark ? AppColors.darkBorder : AppColors.lightBorder),
                      ),
                    ),
                    child: Icon(
                      widget.module.icon,
                      size: 26,
                      color: widget.isSelected
                          ? Colors.white
                          : (isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary),
                    ),
                  ),

                  AppSpacing.w16,

                  // Title & Description
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.module.title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: titleColor,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          widget.module.description,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w400,
                            color: descColor,
                            height: 1.35,
                          ),
                        ),
                      ],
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
}
