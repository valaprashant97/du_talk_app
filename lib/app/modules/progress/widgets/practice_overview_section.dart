import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_spacing.dart';
import '../controllers/progress_controller.dart';
import 'stat_card.dart';

class PracticeOverviewSection extends GetView<ProgressController> {
  const PracticeOverviewSection({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final stats = controller.overviewStats;

      return LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;

          int crossAxisCount = 4;
          double mainAxisExtent = 154;

          if (width < 600) {
            crossAxisCount = 1;
            mainAxisExtent = 140;
          } else if (width < 960) {
            crossAxisCount = 2;
            mainAxisExtent = 148;
          }

          final cardPracticeTime = StatCard(
            title: 'Avg Practice Time',
            value: stats.avgPracticeTime,
            label: 'Avg Time Per Session',
            icon: Icons.access_time_rounded,
            trendText: stats.avgPracticeTimeTrend,
            trendPositive: !stats.avgPracticeTimeTrend.startsWith('-'),
          );

          final cardTotalSessions = StatCard(
            title: 'Total Sessions',
            value: '${stats.totalSessions}',
            label: 'Sessions Completed',
            icon: Icons.check_circle_outline_rounded,
            trendText: stats.totalSessionsTrend,
            trendPositive: !stats.totalSessionsTrend.startsWith('-'),
          );

          final cardAvgMessages = StatCard(
            title: 'Avg Messages',
            value: '${stats.avgMessages}',
            label: 'Avg Messages Per Session',
            icon: Icons.chat_bubble_outline_rounded,
            trendText: stats.avgMessagesTrend,
            trendPositive: !stats.avgMessagesTrend.startsWith('-'),
          );

          final cardOverallScore = StatCard(
            title: 'Avg Overall Score',
            value: stats.avgScoreFormatted,
            label: 'Overall Performance',
            icon: Icons.insights_rounded,
            trendText: stats.avgScoreTrend,
            trendPositive: !stats.avgScoreTrend.startsWith('-'),
            progressValue: stats.scoreProgress,
          );

          final cards = [
            cardOverallScore,
            cardPracticeTime,
            cardTotalSessions,
            cardAvgMessages,
          ];

          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: cards.length,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: crossAxisCount,
              crossAxisSpacing: AppSpacing.md,
              mainAxisSpacing: AppSpacing.md,
              mainAxisExtent: mainAxisExtent,
            ),
            itemBuilder: (context, index) => cards[index],
          );
        },
      );
    });
  }
}