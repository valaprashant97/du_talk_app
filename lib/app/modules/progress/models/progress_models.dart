import 'package:flutter/material.dart';
import '../../../data/enums/practice_enums.dart';

enum TimePeriod {
  last7Days,
  last30Days,
  allTime;

  String get label {
    switch (this) {
      case TimePeriod.last7Days:
        return 'Last 7 Days';
      case TimePeriod.last30Days:
        return 'Last 30 Days';
      case TimePeriod.allTime:
        return 'All Time';
    }
  }

  bool isWithinPeriod(DateTime dateTime) {
    final now = DateTime.now();
    switch (this) {
      case TimePeriod.last7Days:
        return dateTime.isAfter(now.subtract(const Duration(days: 7)));
      case TimePeriod.last30Days:
        return dateTime.isAfter(now.subtract(const Duration(days: 30)));
      case TimePeriod.allTime:
        return true;
    }
  }

  Duration? get previousPeriodOffset {
    switch (this) {
      case TimePeriod.last7Days:
        return const Duration(days: 7);
      case TimePeriod.last30Days:
        return const Duration(days: 30);
      case TimePeriod.allTime:
        return null;
    }
  }
}

enum ProgressFeedbackFilter {
  all,
  englishConversation,
  mockInterview;

  String get label {
    switch (this) {
      case ProgressFeedbackFilter.all:
        return 'All';
      case ProgressFeedbackFilter.englishConversation:
        return 'English Conversation';
      case ProgressFeedbackFilter.mockInterview:
        return 'Interviews';
    }
  }

  IconData get icon {
    switch (this) {
      case ProgressFeedbackFilter.all:
        return Icons.grid_view_rounded;
      case ProgressFeedbackFilter.englishConversation:
        return Icons.translate_rounded;
      case ProgressFeedbackFilter.mockInterview:
        return Icons.business_center_rounded;
    }
  }

  bool matches(PracticeModule module) {
    switch (this) {
      case ProgressFeedbackFilter.all:
        return true;
      case ProgressFeedbackFilter.englishConversation:
        return module == PracticeModule.englishConversation;
      case ProgressFeedbackFilter.mockInterview:
        return module == PracticeModule.mockInterview;
    }
  }
}

class PracticeOverviewStats {
  final String avgPracticeTime;
  final String avgPracticeTimeTrend;
  final int totalSessions;
  final String totalSessionsTrend;
  final int avgMessages;
  final String avgMessagesTrend;
  final int avgScore;
  final String avgScoreFormatted;
  final String avgScoreTrend;
  final double scoreProgress;

  const PracticeOverviewStats({
    required this.avgPracticeTime,
    required this.avgPracticeTimeTrend,
    required this.totalSessions,
    required this.totalSessionsTrend,
    required this.avgMessages,
    required this.avgMessagesTrend,
    required this.avgScore,
    required this.avgScoreFormatted,
    required this.avgScoreTrend,
    required this.scoreProgress,
  });

  factory PracticeOverviewStats.empty() {
    return const PracticeOverviewStats(
      avgPracticeTime: '0m 0s',
      avgPracticeTimeTrend: '+0%',
      totalSessions: 0,
      totalSessionsTrend: '+0%',
      avgMessages: 0,
      avgMessagesTrend: '+0%',
      avgScore: 0,
      avgScoreFormatted: '0/100',
      avgScoreTrend: '+0%',
      scoreProgress: 0.0,
    );
  }
}
