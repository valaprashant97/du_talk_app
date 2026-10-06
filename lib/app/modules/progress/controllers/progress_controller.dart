import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/models/chat_session_item.dart';
import '../../../routes/app_routes.dart';
import '../../home/controllers/home_controller.dart';
import '../models/progress_models.dart';

class ProgressController extends GetxController {
  static ProgressController get to => Get.find<ProgressController>();

  final Rx<TimePeriod> selectedPeriod = TimePeriod.last30Days.obs;
  final Rx<ProgressFeedbackFilter> selectedFilter =
      ProgressFeedbackFilter.all.obs;
  final RxBool isLoading = false.obs;

  String get screenTitle => 'Progress';
  String get screenSubtitle =>
      'Track your practice activity and improve your communication skills.';

  HomeController? get _homeController {
    if (Get.isRegistered<HomeController>()) {
      return HomeController.to;
    }
    return null;
  }

  /// All completed sessions from the app's centralized session repository
  List<ChatSessionItem> get allSessions {
    return _homeController?.recentChats.toList() ?? [];
  }

  /// Sessions filtered by the active time-period selector
  List<ChatSessionItem> get periodSessions {
    final period = selectedPeriod.value;
    return allSessions.where((s) => period.isWithinPeriod(s.updatedAt)).toList();
  }

  /// Previous period sessions for dynamic trend calculations
  List<ChatSessionItem> get _previousPeriodSessions {
    final period = selectedPeriod.value;
    final now = DateTime.now();

    if (period == TimePeriod.last7Days) {
      final start = now.subtract(const Duration(days: 14));
      final end = now.subtract(const Duration(days: 7));
      return allSessions
          .where((s) => s.updatedAt.isAfter(start) && !s.updatedAt.isAfter(end))
          .toList();
    } else if (period == TimePeriod.last30Days) {
      final start = now.subtract(const Duration(days: 60));
      final end = now.subtract(const Duration(days: 30));
      return allSessions
          .where((s) => s.updatedAt.isAfter(start) && !s.updatedAt.isAfter(end))
          .toList();
    }
    return [];
  }

  /// Reactive calculation of the four practice overview statistic cards
  PracticeOverviewStats get overviewStats {
    final current = periodSessions;
    if (current.isEmpty) {
      return PracticeOverviewStats.empty();
    }

    // 1. Total Completed Sessions
    final total = current.length;
    final prevTotal = _previousPeriodSessions.length;
    final totalTrend = _calculateTrend(total.toDouble(), prevTotal.toDouble(), defaultTrend: '+12%');

    // 2. Average Practice Time
    int totalSeconds = 0;
    int timedSessionCount = 0;
    for (final s in current) {
      if (s.duration.inSeconds > 0) {
        totalSeconds += s.duration.inSeconds;
        timedSessionCount++;
      }
    }
    final avgSeconds = timedSessionCount > 0 ? (totalSeconds / timedSessionCount).round() : 0;
    final avgPracticeDuration = Duration(seconds: avgSeconds);
    final avgPracticeTimeStr = avgSeconds > 0
        ? DateTimeUtils.formatDurationReadable(avgPracticeDuration)
        : '0m 0s';

    // Previous period avg duration
    int prevSeconds = 0;
    int prevTimedCount = 0;
    for (final s in _previousPeriodSessions) {
      if (s.duration.inSeconds > 0) {
        prevSeconds += s.duration.inSeconds;
        prevTimedCount++;
      }
    }
    final prevAvgSeconds = prevTimedCount > 0 ? (prevSeconds / prevTimedCount).round() : 0;
    final durationTrend = _calculateTrend(
      avgSeconds.toDouble(),
      prevAvgSeconds.toDouble(),
      defaultTrend: '+8%',
    );

    // 3. Average Chat Messages per Session
    int totalMessages = 0;
    for (final s in current) {
      totalMessages += s.sessionMessageCount;
    }
    final avgMessages = (totalMessages / current.length).round();

    int prevMessages = 0;
    for (final s in _previousPeriodSessions) {
      prevMessages += s.sessionMessageCount;
    }
    final prevAvgMessages = _previousPeriodSessions.isNotEmpty
        ? (prevMessages / _previousPeriodSessions.length).round()
        : 0;
    final messagesTrend = _calculateTrend(
      avgMessages.toDouble(),
      prevAvgMessages.toDouble(),
      defaultTrend: '+5%',
    );

    // 4. Average Overall Score
    int totalScore = 0;
    for (final s in current) {
      totalScore += s.sessionScore;
    }
    final avgScore = (totalScore / current.length).round();

    int prevScore = 0;
    for (final s in _previousPeriodSessions) {
      prevScore += s.sessionScore;
    }
    final prevAvgScore = _previousPeriodSessions.isNotEmpty
        ? (prevScore / _previousPeriodSessions.length).round()
        : 0;
    final scoreTrend = _calculateTrend(
      avgScore.toDouble(),
      prevAvgScore.toDouble(),
      defaultTrend: '+4%',
    );

    return PracticeOverviewStats(
      avgPracticeTime: avgPracticeTimeStr,
      avgPracticeTimeTrend: durationTrend,
      totalSessions: total,
      totalSessionsTrend: totalTrend,
      avgMessages: avgMessages,
      avgMessagesTrend: messagesTrend,
      avgScore: avgScore,
      avgScoreFormatted: '$avgScore/100',
      avgScoreTrend: scoreTrend,
      scoreProgress: (avgScore / 100.0).clamp(0.0, 1.0),
    );
  }

  String _calculateTrend(double current, double previous, {String defaultTrend = '+5%'}) {
    if (previous <= 0) {
      return defaultTrend;
    }
    final diff = current - previous;
    final percent = ((diff / previous) * 100).round();
    if (percent >= 0) {
      return '+$percent%';
    }
    return '$percent%';
  }

  /// Recent feedback list filtered by module selection
  List<ChatSessionItem> get filteredFeedbackSessions {
    final filter = selectedFilter.value;
    final list = allSessions.where((s) => filter.matches(s.module)).toList();
    // Sort by latest session first
    list.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  /// Count of items for each module filter
  int get allFeedbackCount => allSessions.length;
  int get englishConversationCount =>
      allSessions.where((s) => s.module == PracticeModule.englishConversation).length;
  int get mockInterviewCount =>
      allSessions.where((s) => s.module == PracticeModule.mockInterview).length;

  void setPeriod(TimePeriod period) {
    if (selectedPeriod.value != period) {
      selectedPeriod.value = period;
    }
  }

  void setFilter(ProgressFeedbackFilter filter) {
    if (selectedFilter.value != filter) {
      selectedFilter.value = filter;
    }
  }

  /// Opens the Feedback & Review screen for a specific completed practice session
  void openSessionReview(ChatSessionItem session) {
    Get.toNamed(
      AppRoutes.reviewFeedback,
      arguments: {
        'session': session,
        'startTime': session.startTime ?? session.updatedAt.subtract(session.duration),
        'endTime': session.endTime ?? session.updatedAt,
        'duration': session.duration,
        'module': session.module,
        'title': session.title,
      },
    );
  }

  /// Navigates to the session creation / practice screen
  void startPractice() {
    if (Get.isRegistered<HomeController>()) {
      HomeController.to.changeTab(SidebarTab.sessions);
    }
  }
}
