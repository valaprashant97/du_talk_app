import 'dart:math' as math;
import 'package:contribution_heatmap/contribution_heatmap.dart'
    hide ContributionHeatmap;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../controllers/profile_controller.dart';

class ProfileActivityHeatmap extends StatefulWidget {
  const ProfileActivityHeatmap({super.key});

  @override
  State<ProfileActivityHeatmap> createState() => _ProfileActivityHeatmapState();
}

class _ProfileActivityHeatmapState extends State<ProfileActivityHeatmap> {
  late final ScrollController _horizontalScrollController;
  DateTime? _hoveredDate;
  DailyActivitySummary? _hoveredSummary;
  bool _isHoveredFuture = false;
  Rect? _hoveredCellRect;

  @override
  void initState() {
    super.initState();
    _horizontalScrollController = ScrollController();
  }

  @override
  void dispose() {
    _horizontalScrollController.dispose();
    super.dispose();
  }

  /// Maps session count to 4 distinct activity intensity levels (1, 2, 3, 4+).
  static int _getActivityIntensityLevel(int count) {
    if (count <= 0) return 0;
    if (count == 1) return 1;
    if (count == 2) return 2;
    if (count == 3) return 3;
    return 4; // 4 or more completed sessions
  }

  /// Returns smooth theme-adaptive color based on session intensity and future status.
  Color _getContributionColor({
    required int count,
    required bool isFuture,
    required bool isDark,
  }) {
    // 1. Future Dates: Muted inactive tone
    if (isFuture) {
      return isDark
          ? AppColors.darkCard.withValues(alpha: 0.35)
          : AppColors.lightCard.withValues(alpha: 0.45);
    }

    // 2. No Activity Days (Past or Today with 0 sessions): Standard card surface
    if (count <= 0) {
      return isDark ? AppColors.darkCard : AppColors.lightCard;
    }

    // 3. Days with Activity: Graduated intensity based on completed sessions
    final level = _getActivityIntensityLevel(count);
    if (isDark) {
      switch (level) {
        case 1:
          return const Color(0xFF384358); // Subtle slate blue
        case 2:
          return const Color(0xFF5A6B88); // Medium slate blue
        case 3:
          return const Color(0xFF8E9EB8); // Bright slate
        case 4:
        default:
          return AppColors.primaryLight; // Color(0xFFD4D4D8) - Maximum intensity
      }
    } else {
      switch (level) {
        case 1:
          return const Color(0xFFCBD5E1); // Light slate
        case 2:
          return const Color(0xFF94A3B8); // Medium slate
        case 3:
          return const Color(0xFF475569); // Dark slate
        case 4:
        default:
          return AppColors.primary; // Color(0xFF242936) - Maximum intensity
      }
    }
  }

  List<DateTime?> _buildDateSequence(DateTime minDate, DateTime maxDate) {
    final startWeekday = DateTime.monday;
    final diffStart = (minDate.weekday - startWeekday + 7) % 7;
    final firstDayAligned = DateTime.utc(
      minDate.year,
      minDate.month,
      minDate.day,
    ).subtract(Duration(days: diffStart));

    final diffEnd = (startWeekday + 6 - maxDate.weekday + 7) % 7;
    final lastDayAligned = DateTime.utc(
      maxDate.year,
      maxDate.month,
      maxDate.day,
    ).add(Duration(days: diffEnd));

    final minUtc = DateTime.utc(minDate.year, minDate.month, minDate.day);
    final maxUtc = DateTime.utc(maxDate.year, maxDate.month, maxDate.day);

    final sequence = <DateTime?>[];
    DateTime cursor = firstDayAligned;
    while (!cursor.isAfter(lastDayAligned)) {
      if (cursor.isBefore(minUtc) || cursor.isAfter(maxUtc)) {
        sequence.add(null);
      } else {
        sequence.add(cursor);
      }
      cursor = cursor.add(const Duration(days: 1));
    }
    while (sequence.length % 7 != 0) {
      sequence.add(null);
    }
    return sequence;
  }

  String _formatTooltipDate(DateTime date) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday'
    ];
    final weekday = weekdays[date.weekday - 1];
    return '$weekday, ${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  String _formatContributionCount(int count) {
    if (count == 0) return 'No practice activity';
    if (count == 1) return '1 practice session';
    return '$count practice sessions';
  }

  void _clearHover() {
    if (_hoveredDate != null) {
      setState(() {
        _hoveredDate = null;
        _hoveredSummary = null;
        _hoveredCellRect = null;
        _isHoveredFuture = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final mutedTextColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    final controller = Get.isRegistered<ProfileController>()
        ? Get.find<ProfileController>()
        : Get.put(ProfileController());

    return Obx(() {
      final entries = controller.contributionEntries;
      final minDate = controller.minDate;
      final maxDate = controller.maxDate;
      final dateSequence = _buildDateSequence(minDate, maxDate);
      final totalCols = (dateSequence.length / 7).ceil();

      final now = DateTime.now();
      final todayUtc = DateTime.utc(now.year, now.month, now.day);

      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(AppSpacing.lg),
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          border: Border.all(color: borderColor, width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // --- HEADER ---
            Text(
              'Daily Activity & Contributions',
              style: AppTypography.sectionTitle.copyWith(
                color: primaryTextColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              'Practice sessions and interview activities from January to December',
              style: AppTypography.cardSubtitle.copyWith(
                color: secondaryTextColor,
              ),
            ),

            AppSpacing.h16,
            Divider(height: 1, thickness: 1, color: borderColor),
            AppSpacing.h12,

            // --- CONTRIBUTION HEATMAP VIEWPORT ---
            LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = constraints.maxWidth;

                final weekdayStyle = TextStyle(
                  fontSize: 10,
                  color: mutedTextColor,
                  fontWeight: FontWeight.w500,
                );

                final monthStyle = TextStyle(
                  fontSize: 11,
                  color: isDark
                      ? AppColors.darkTextSecondary
                      : AppColors.lightTextSecondary,
                  fontWeight: FontWeight.w500,
                );

                final textScaler = MediaQuery.textScalerOf(context);

                // Measure weekday label width
                final weekdayNames = [
                  'Mon',
                  'Tue',
                  'Wed',
                  'Thu',
                  'Fri',
                  'Sat',
                  'Sun'
                ];
                double maxWeekdayWidth = 0;
                for (final name in weekdayNames) {
                  final tp = TextPainter(
                    text: TextSpan(text: name, style: weekdayStyle),
                    textDirection: TextDirection.ltr,
                    textScaler: textScaler,
                  )..layout();
                  maxWeekdayWidth = math.max(maxWeekdayWidth, tp.width);
                }
                final leftLabelWidth = maxWeekdayWidth + 8.0;

                // Measure month label height
                final monthTp = TextPainter(
                  text: TextSpan(text: 'MMM', style: monthStyle),
                  textDirection: TextDirection.ltr,
                  textScaler: textScaler,
                )..layout();
                final topLabelHeight = monthTp.height + 6.0;

                const horizontalPadding = 8.0;
                final availableGridWidth =
                    availableWidth - leftLabelWidth - horizontalPadding;

                double cellSpacing = 3.0;
                double cellSize = totalCols > 0
                    ? (availableGridWidth - (totalCols - 1) * cellSpacing) /
                        totalCols
                    : 12.0;

                if (!availableWidth.isFinite ||
                    cellSize < 12.0 ||
                    availableGridWidth <= 0) {
                  cellSize = 12.0;
                  cellSpacing = 3.0;
                } else {
                  cellSpacing = (cellSize * 0.22).clamp(3.0, 5.0);
                  cellSize =
                      ((availableGridWidth - (totalCols - 1) * cellSpacing) /
                              totalCols)
                          .clamp(12.0, 24.0);
                }

                final cellRadius = (cellSize * 0.16).clamp(2.0, 4.0);

                final totalHeatmapWidth = horizontalPadding +
                    leftLabelWidth +
                    totalCols * cellSize +
                    (totalCols - 1) * cellSpacing;

                void handleHover(Offset localPos) {
                  final gridLeft = 4.0 + leftLabelWidth;
                  final gridTop = 8.0 + topLabelHeight;

                  final gridX = localPos.dx - gridLeft;
                  final gridY = localPos.dy - gridTop;

                  if (gridX < 0 || gridY < 0) {
                    _clearHover();
                    return;
                  }

                  final cellWithSpacing = cellSize + cellSpacing;
                  final col = (gridX / cellWithSpacing).floor();
                  final row = (gridY / cellWithSpacing).floor();

                  if (col < 0 || col >= totalCols || row < 0 || row >= 7) {
                    _clearHover();
                    return;
                  }

                  final index = col * 7 + row;
                  if (index >= dateSequence.length ||
                      dateSequence[index] == null) {
                    _clearHover();
                    return;
                  }

                  final date = dateSequence[index]!;
                  final dateKey = DateTime.utc(date.year, date.month, date.day);
                  final isFuture = dateKey.isAfter(todayUtc);
                  final summary = controller.getDailySummary(date);
                  final rect = Rect.fromLTWH(
                    gridLeft + col * cellWithSpacing,
                    gridTop + row * cellWithSpacing,
                    cellSize,
                    cellSize,
                  );

                  if (_hoveredDate != date || _hoveredCellRect != rect) {
                    setState(() {
                      _hoveredDate = date;
                      _hoveredSummary = summary;
                      _isHoveredFuture = isFuture;
                      _hoveredCellRect = rect;
                    });
                  }
                }

                return Scrollbar(
                  controller: _horizontalScrollController,
                  thumbVisibility: false,
                  child: SingleChildScrollView(
                    controller: _horizontalScrollController,
                    scrollDirection: Axis.horizontal,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          MouseRegion(
                            onHover: (event) =>
                                handleHover(event.localPosition),
                            onExit: (_) => _clearHover(),
                            child: ContributionHeatmap(
                              entries: entries,
                              minDate: minDate,
                              maxDate: maxDate,
                              cellSize: cellSize,
                              cellSpacing: cellSpacing,
                              cellRadius: cellRadius,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 8,
                              ),
                              showMonthLabels: true,
                              weekdayLabel: WeekdayLabel.full,
                              startWeekday: DateTime.monday,
                              colorBuilder: (value, isFuture) =>
                                  _getContributionColor(
                                count: value,
                                isFuture: isFuture,
                                isDark: isDark,
                              ),
                              monthTextStyle: TextStyle(
                                fontSize: (cellSize * 0.85).clamp(10.0, 13.0),
                                color: isDark
                                    ? AppColors.darkTextSecondary
                                    : AppColors.lightTextSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                              weekdayTextStyle: TextStyle(
                                fontSize: (cellSize * 0.8).clamp(9.0, 12.0),
                                color: mutedTextColor,
                                fontWeight: FontWeight.w500,
                              ),
                              leftLabelWidth: leftLabelWidth,
                              topLabelHeight: topLabelHeight,
                              dateSequence: dateSequence,
                            ),
                          ),

                          // --- HOVER TOOLTIP BALLOON ---
                          if (_hoveredDate != null && _hoveredCellRect != null)
                            Positioned(
                              left: (_hoveredCellRect!.center.dx - 95).clamp(
                                4.0,
                                math.max(4.0, totalHeatmapWidth - 200),
                              ),
                              top: _hoveredCellRect!.top >= 58
                                  ? _hoveredCellRect!.top - 54
                                  : _hoveredCellRect!.bottom + 8,
                              child: IgnorePointer(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isDark
                                        ? const Color(0xFF1E2433)
                                        : AppColors.primaryDark,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: isDark
                                          ? AppColors.darkBorder
                                          : AppColors.primary,
                                      width: 1,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: isDark ? 0.5 : 0.25,
                                        ),
                                        blurRadius: 8,
                                        offset: const Offset(0, 3),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        _formatTooltipDate(_hoveredDate!),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      if (_isHoveredFuture)
                                        Text(
                                          'No activity (Future date)',
                                          style: TextStyle(
                                            color: AppColors.darkTextMuted,
                                            fontSize: 10,
                                            fontStyle: FontStyle.italic,
                                          ),
                                        )
                                      else if (_hoveredSummary == null ||
                                          _hoveredSummary!.totalCount == 0)
                                        Text(
                                          'No practice activity',
                                          style: TextStyle(
                                            color: AppColors.darkTextMuted,
                                            fontSize: 10,
                                          ),
                                        )
                                      else ...[
                                        Text(
                                          _formatContributionCount(
                                              _hoveredSummary!.totalCount),
                                          style: TextStyle(
                                            color: isDark
                                                ? AppColors.primaryLight
                                                : Colors.white,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        if (_hoveredSummary!.englishCount > 0 &&
                                            _hoveredSummary!.interviewCount > 0)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: Text(
                                              '${_hoveredSummary!.englishCount} English · ${_hoveredSummary!.interviewCount} Mock Interview',
                                              style: TextStyle(
                                                color:
                                                    AppColors.darkTextSecondary,
                                                fontSize: 9.5,
                                              ),
                                            ),
                                          )
                                        else if (_hoveredSummary!.englishCount >
                                            0)
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: Text(
                                              'English Conversation',
                                              style: TextStyle(
                                                color:
                                                    AppColors.darkTextSecondary,
                                                fontSize: 9.5,
                                              ),
                                            ),
                                          )
                                        else
                                          Padding(
                                            padding:
                                                const EdgeInsets.only(top: 2),
                                            child: Text(
                                              'Mock Interview',
                                              style: TextStyle(
                                                color:
                                                    AppColors.darkTextSecondary,
                                                fontSize: 9.5,
                                              ),
                                            ),
                                          ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      );
    });
  }
}

/// Custom painted heatmap widget that strictly renders valid Jan 1 - Dec 31 cells
class ContributionHeatmap extends StatelessWidget {
  final List<ContributionEntry> entries;
  final DateTime minDate;
  final DateTime maxDate;
  final double cellSize;
  final double cellSpacing;
  final double cellRadius;
  final EdgeInsets padding;
  final bool showMonthLabels;
  final WeekdayLabel weekdayLabel;
  final int startWeekday;
  final Color Function(int value, bool isFuture) colorBuilder;
  final TextStyle monthTextStyle;
  final TextStyle weekdayTextStyle;
  final double leftLabelWidth;
  final double topLabelHeight;
  final List<DateTime?> dateSequence;

  const ContributionHeatmap({
    super.key,
    required this.entries,
    required this.minDate,
    required this.maxDate,
    required this.cellSize,
    required this.cellSpacing,
    required this.cellRadius,
    required this.padding,
    required this.showMonthLabels,
    required this.weekdayLabel,
    required this.startWeekday,
    required this.colorBuilder,
    required this.monthTextStyle,
    required this.weekdayTextStyle,
    required this.leftLabelWidth,
    required this.topLabelHeight,
    required this.dateSequence,
  });

  @override
  Widget build(BuildContext context) {
    final totalCols = (dateSequence.length / 7).ceil();
    final gridWidth =
        totalCols * cellSize + math.max(0, totalCols - 1) * cellSpacing;
    final gridHeight = 7 * cellSize + 6 * cellSpacing;

    final totalWidth = padding.horizontal + leftLabelWidth + gridWidth;
    final totalHeight = padding.vertical + topLabelHeight + gridHeight;

    final countMap = <DateTime, int>{
      for (final entry in entries)
        DateTime.utc(entry.date.year, entry.date.month, entry.date.day):
            entry.count,
    };

    return CustomPaint(
      size: Size(totalWidth, totalHeight),
      painter: _ContributionHeatmapPainter(
        dateSequence: dateSequence,
        countMap: countMap,
        minDate: minDate,
        maxDate: maxDate,
        cellSize: cellSize,
        cellSpacing: cellSpacing,
        cellRadius: cellRadius,
        padding: padding,
        showMonthLabels: showMonthLabels,
        weekdayLabel: weekdayLabel,
        startWeekday: startWeekday,
        colorBuilder: colorBuilder,
        monthTextStyle: monthTextStyle,
        weekdayTextStyle: weekdayTextStyle,
        leftLabelWidth: leftLabelWidth,
        topLabelHeight: topLabelHeight,
        textScaler: MediaQuery.textScalerOf(context),
      ),
    );
  }
}

class _ContributionHeatmapPainter extends CustomPainter {
  final List<DateTime?> dateSequence;
  final Map<DateTime, int> countMap;
  final DateTime minDate;
  final DateTime maxDate;
  final double cellSize;
  final double cellSpacing;
  final double cellRadius;
  final EdgeInsets padding;
  final bool showMonthLabels;
  final WeekdayLabel weekdayLabel;
  final int startWeekday;
  final Color Function(int value, bool isFuture) colorBuilder;
  final TextStyle monthTextStyle;
  final TextStyle weekdayTextStyle;
  final double leftLabelWidth;
  final double topLabelHeight;
  final TextScaler textScaler;

  _ContributionHeatmapPainter({
    required this.dateSequence,
    required this.countMap,
    required this.minDate,
    required this.maxDate,
    required this.cellSize,
    required this.cellSpacing,
    required this.cellRadius,
    required this.padding,
    required this.showMonthLabels,
    required this.weekdayLabel,
    required this.startWeekday,
    required this.colorBuilder,
    required this.monthTextStyle,
    required this.weekdayTextStyle,
    required this.leftLabelWidth,
    required this.topLabelHeight,
    required this.textScaler,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final gridOrigin =
        Offset(padding.left + leftLabelWidth, padding.top + topLabelHeight);

    // 1. Paint Weekday Labels (Mon, Tue, Wed, Thu, Fri, Sat, Sun)
    final weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    for (int r = 0; r < 7; r++) {
      final name = weekdayNames[r];
      final tp = TextPainter(
        text: TextSpan(text: name, style: weekdayTextStyle),
        textDirection: TextDirection.ltr,
        textScaler: textScaler,
      )..layout();

      final y = gridOrigin.dy +
          r * (cellSize + cellSpacing) +
          (cellSize - tp.height) / 2;
      tp.paint(canvas, Offset(padding.left, y));
    }

    // 2. Paint Month Labels (Jan, Feb, ..., Dec)
    if (showMonthLabels) {
      const monthNames = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec'
      ];
      int lastPaintedMonth = -1;
      final totalCols = dateSequence.length ~/ 7;

      for (int c = 0; c < totalCols; c++) {
        DateTime? firstValidDateInCol;
        for (int r = 0; r < 7; r++) {
          final idx = c * 7 + r;
          if (idx < dateSequence.length && dateSequence[idx] != null) {
            firstValidDateInCol = dateSequence[idx];
            break;
          }
        }

        if (firstValidDateInCol != null) {
          final m = firstValidDateInCol.month;
          if (m != lastPaintedMonth && firstValidDateInCol.day <= 7) {
            lastPaintedMonth = m;
            final mName = monthNames[m - 1];
            final tp = TextPainter(
              text: TextSpan(text: mName, style: monthTextStyle),
              textDirection: TextDirection.ltr,
              textScaler: textScaler,
            )..layout();

            final x = gridOrigin.dx + c * (cellSize + cellSpacing);
            tp.paint(canvas, Offset(x, padding.top));
          }
        }
      }
    }

    // 3. Paint Daily Activity Cells (STRICTLY ONLY for Jan 1 - Dec 31 dates, no other boxes!)
    final paint = Paint()..isAntiAlias = true;
    final rrectRadius = Radius.circular(cellRadius);

    final now = DateTime.now();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);

    for (int i = 0; i < dateSequence.length; i++) {
      final date = dateSequence[i];
      if (date == null) continue; // SKIP! Other boxes are NOT drawn!

      final c = i ~/ 7;
      final r = i % 7;

      final cellX = gridOrigin.dx + c * (cellSize + cellSpacing);
      final cellY = gridOrigin.dy + r * (cellSize + cellSpacing);
      final cellRect = Rect.fromLTWH(cellX, cellY, cellSize, cellSize);

      final dateKey = DateTime.utc(date.year, date.month, date.day);
      final isFuture = dateKey.isAfter(todayUtc);
      final count = isFuture ? 0 : (countMap[dateKey] ?? 0);

      paint.color = colorBuilder(count, isFuture);

      canvas.drawRRect(
        RRect.fromRectAndRadius(cellRect, rrectRadius),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ContributionHeatmapPainter oldDelegate) {
    return oldDelegate.cellSize != cellSize ||
        oldDelegate.cellSpacing != cellSpacing ||
        oldDelegate.countMap != countMap ||
        oldDelegate.minDate != minDate ||
        oldDelegate.maxDate != maxDate;
  }
}
