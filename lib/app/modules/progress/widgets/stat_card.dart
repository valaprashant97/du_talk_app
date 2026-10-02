import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';

class StatCard extends StatefulWidget {
  final String title;
  final String value;
  final String label;
  final IconData icon;
  final String? trendText;
  final bool trendPositive;
  final double? progressValue;

  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.label,
    required this.icon,
    this.trendText,
    this.trendPositive = true,
    this.progressValue,
  });

  @override
  State<StatCard> createState() => _StatCardState();
}

class _StatCardState extends State<StatCard> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final cardBg = isDark ? AppColors.darkCard : Colors.white;
    final borderColor = _isHovered
        ? (isDark ? const Color(0xFF384252) : const Color(0xFFCBD5E1))
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);

    final titleColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final valueColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final labelColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final iconBg =
        isDark ? const Color(0xFF1E2433) : const Color(0xFFF1F5F9);
    final iconColor =
        isDark ? AppColors.darkTextPrimary : AppColors.primary;

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: borderColor),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? (_isHovered ? 0.35 : 0.2) : (_isHovered ? 0.08 : 0.03)),
              blurRadius: _isHovered ? 12 : 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Top Row: Title + Icon
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: titleColor,
                      letterSpacing: -0.1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    border: Border.all(
                      color: isDark
                          ? const Color(0xFF282F3E)
                          : const Color(0xFFE2E8F0),
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      widget.icon,
                      size: 16,
                      color: iconColor,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Middle: Large Value
            Text(
              widget.value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: valueColor,
                letterSpacing: -0.6,
                height: 1.1,
              ),
            ),

            const SizedBox(height: 6),

            // Optional horizontal progress indicator for score
            if (widget.progressValue != null) ...[
              const SizedBox(height: 2),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppSpacing.radiusFull),
                child: LinearProgressIndicator(
                  value: widget.progressValue!.clamp(0.0, 1.0),
                  minHeight: 5,
                  backgroundColor: isDark
                      ? const Color(0xFF222736)
                      : const Color(0xFFE2E8F0),
                  valueColor: AlwaysStoppedAnimation<Color>(
                    widget.progressValue! >= 0.8
                        ? AppColors.success
                        : (isDark ? AppColors.primaryLight : AppColors.primary),
                  ),
                ),
              ),
              const SizedBox(height: 6),
            ],

            // Bottom Row: Supporting label + Trend tag
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    widget.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w400,
                      color: labelColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (widget.trendText != null && widget.trendText!.isNotEmpty)
                  _buildTrendBadge(isDark),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTrendBadge(bool isDark) {
    final isPos = widget.trendPositive;
    final badgeColor = isPos
        ? (isDark ? const Color(0xFF4ADE80) : const Color(0xFF16A34A))
        : (isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626));
    final badgeBg = isPos
        ? (isDark ? const Color(0x2216A34A) : const Color(0x1816A34A))
        : (isDark ? const Color(0x22DC2626) : const Color(0x18DC2626));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: badgeBg,
        borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
        border: Border.all(
          color: badgeColor.withValues(alpha: 0.25),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isPos ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            size: 12,
            color: badgeColor,
          ),
          const SizedBox(width: 3),
          Text(
            widget.trendText!,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: badgeColor,
            ),
          ),
        ],
      ),
    );
  }
}
