import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show debugPrint, kIsWeb;
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/date_time_utils.dart';
import '../../../data/database/app_database.dart';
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

  /// Internal cache of sessions directly loaded from SQLite database
  final RxList<ChatSessionItem> directDatabaseSessions = <ChatSessionItem>[].obs;

  StreamSubscription? _homeSessionsSubscription;

  String get screenTitle => 'Progress';
  String get screenSubtitle =>
      'Track your practice activity and improve your communication skills.';

  HomeController? get _homeController {
    if (Get.isRegistered<HomeController>()) {
      return HomeController.to;
    }
    return null;
  }

  @override
  void onInit() {
    super.onInit();
    _bindHomeSessionsListener();
    loadSessionsFromDatabase();
  }

  @override
  void onClose() {
    _homeSessionsSubscription?.cancel();
    super.onClose();
  }

  /// Listens to HomeController's reactive recentChats stream to auto-update
  void _bindHomeSessionsListener() {
    if (Get.isRegistered<HomeController>()) {
      final home = HomeController.to;
      if (home.recentChats.isNotEmpty && directDatabaseSessions.isEmpty) {
        directDatabaseSessions.assignAll(home.recentChats);
      }
      _homeSessionsSubscription = home.recentChats.listen((chats) {
        directDatabaseSessions.assignAll(chats);
        update();
      });
    }
  }

  /// Synchronizes completed sessions from SQLite database
  Future<void> loadSessionsFromDatabase() async {
    if (!kIsWeb &&
        Platform.environment.containsKey('FLUTTER_TEST') &&
        !AppDatabase.instance.isInitialized) {
      return;
    }
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final sessions =
          await AppDatabase.instance.chatSessionDao.getAllSessions();
      directDatabaseSessions.assignAll(sessions);
    } catch (e) {
      debugPrint('[ProgressController] Note loading sessions from SQLite: $e');
    }
  }

  /// Manually trigger reload of sessions from database
  Future<void> reloadSessions() async {
    isLoading.value = true;
    try {
      await loadSessionsFromDatabase();
      if (_homeController != null) {
        await _homeController!.reloadSessionsFromDatabase();
      }
      update();
    } finally {
      isLoading.value = false;
    }
  }

  /// Injects test sessions directly for unit testing
  void setSessionsForTesting(List<ChatSessionItem> sessions) {
    directDatabaseSessions.assignAll(sessions);
    update();
  }

  /// Callback when a session is completed and persisted
  void onSessionCompleted(ChatSessionItem session) {
    final idx = directDatabaseSessions.indexWhere((s) => s.id == session.id);
    if (idx != -1) {
      directDatabaseSessions[idx] = session;
    } else {
      directDatabaseSessions.insert(0, session);
    }
    update();
  }

  /// Callback when a session is deleted
  void onSessionDeleted(String id) {
    directDatabaseSessions.removeWhere((s) => s.id == id);
    update();
  }

  /// All raw sessions available from reactive SQLite / HomeController sync
  List<ChatSessionItem> get allSessions {
    return directDatabaseSessions.toList();
  }

  /// Evaluates whether a session is genuinely completed and eligible for progress analytics.
  /// Excludes incomplete, deleted, empty, or un-evaluated sessions.
  static bool isValidCompletedSession(ChatSessionItem s) {
    if (s.id.trim().isEmpty) return false;
    if (s.title.trim().isEmpty) return false;
    // An incomplete or abandoned session has no score or zero/negative score
    if (s.score == null || s.score! <= 0 || s.score! > 100) return false;
    // A completed session must have at least 1 recorded message
    final msgCount = s.messageCount ?? 0;
    if (msgCount <= 0) return false;
    return true;
  }

  /// Valid completed sessions eligible for progress analytics
  List<ChatSessionItem> get allCompletedSessions {
    return allSessions.where(isValidCompletedSession).toList();
  }

  /// Sessions filtered by the active time-period selector
  List<ChatSessionItem> get periodSessions {
    final period = selectedPeriod.value;
    return allCompletedSessions.where((s) {
      final sessionDate = s.endTime ?? s.updatedAt;
      return period.isWithinPeriod(sessionDate);
    }).toList();
  }

  /// Sessions filtered by both the active time-period and module filter
  List<ChatSessionItem> get filteredPeriodSessions {
    final filter = selectedFilter.value;
    return periodSessions.where((s) => filter.matches(s.module)).toList();
  }

  /// Previous period sessions for dynamic period-over-period trend calculations
  List<ChatSessionItem> get _previousPeriodSessions {
    final period = selectedPeriod.value;
    final filter = selectedFilter.value;
    final now = DateTime.now();

    if (period == TimePeriod.last7Days) {
      final start = now.subtract(const Duration(days: 14));
      final end = now.subtract(const Duration(days: 7));
      return allCompletedSessions.where((s) {
        if (!filter.matches(s.module)) return false;
        final sessionDate = s.endTime ?? s.updatedAt;
        return !sessionDate.isBefore(start) && sessionDate.isBefore(end);
      }).toList();
    } else if (period == TimePeriod.last30Days) {
      final start = now.subtract(const Duration(days: 60));
      final end = now.subtract(const Duration(days: 30));
      return allCompletedSessions.where((s) {
        if (!filter.matches(s.module)) return false;
        final sessionDate = s.endTime ?? s.updatedAt;
        return !sessionDate.isBefore(start) && sessionDate.isBefore(end);
      }).toList();
    }
    return [];
  }

  /// Reactive calculation of the four practice overview statistic cards
  PracticeOverviewStats get overviewStats {
    final current = filteredPeriodSessions;
    final previous = _previousPeriodSessions;
    if (current.isEmpty && previous.isEmpty) {
      return PracticeOverviewStats.empty();
    }

    final isAllTime = selectedPeriod.value == TimePeriod.allTime;

    // When the prior calendar window has no sessions (e.g., new user with
    // multiple sessions in the current period), compare against the baseline
    // before the latest session so trends reflect real progress.
    final List<ChatSessionItem> baseline;
    if (!isAllTime && previous.isEmpty && current.length >= 2) {
      final sorted = List<ChatSessionItem>.from(current)
        ..sort((a, b) {
          final aDate = a.endTime ?? a.updatedAt;
          final bDate = b.endTime ?? b.updatedAt;
          return aDate.compareTo(bDate);
        });
      baseline = sorted.sublist(0, sorted.length - 1);
    } else {
      baseline = previous;
    }

    // 1. Total Completed Sessions
    final total = current.length;
    final prevTotal = baseline.length;
    final totalTrend = _calculateTrend(
      total.toDouble(),
      prevTotal.toDouble(),
      isAllTime: isAllTime,
    );

    // 2. Average Practice Time
    int totalSeconds = 0;
    int timedSessionCount = 0;
    for (final s in current) {
      final sec = s.duration.isNegative ? 0 : s.duration.inSeconds;
      if (sec > 0) {
        totalSeconds += sec;
        timedSessionCount++;
      }
    }
    final avgSeconds =
        timedSessionCount > 0 ? (totalSeconds / timedSessionCount).round() : 0;
    final avgPracticeDuration = Duration(seconds: avgSeconds);
    final avgPracticeTimeStr = avgSeconds > 0
        ? DateTimeUtils.formatDurationReadable(avgPracticeDuration)
        : '0m 0s';

    // Previous period avg duration
    int prevSeconds = 0;
    int prevTimedCount = 0;
    for (final s in baseline) {
      final sec = s.duration.isNegative ? 0 : s.duration.inSeconds;
      if (sec > 0) {
        prevSeconds += sec;
        prevTimedCount++;
      }
    }
    final prevAvgSeconds =
        prevTimedCount > 0 ? (prevSeconds / prevTimedCount).round() : 0;
    final durationTrend = _calculateTrend(
      avgSeconds.toDouble(),
      prevAvgSeconds.toDouble(),
      isAllTime: isAllTime,
    );

    // 3. Average Chat Messages per Session
    int totalMessages = 0;
    for (final s in current) {
      totalMessages += (s.messageCount ?? 0);
    }
    final avgMessages =
        current.isNotEmpty ? (totalMessages / current.length).round() : 0;

    int prevMessages = 0;
    for (final s in baseline) {
      prevMessages += (s.messageCount ?? 0);
    }
    final prevAvgMessages = baseline.isNotEmpty
        ? (prevMessages / baseline.length).round()
        : 0;
    final messagesTrend = _calculateTrend(
      avgMessages.toDouble(),
      prevAvgMessages.toDouble(),
      isAllTime: isAllTime,
    );

    // 4. Average Overall Score
    int totalScore = 0;
    for (final s in current) {
      totalScore += (s.score ?? 0);
    }
    final avgScore =
        current.isNotEmpty ? (totalScore / current.length).round() : 0;

    int prevScore = 0;
    for (final s in baseline) {
      prevScore += (s.score ?? 0);
    }
    final prevAvgScore = baseline.isNotEmpty
        ? (prevScore / baseline.length).round()
        : 0;
    final scoreTrend = _calculateTrend(
      avgScore.toDouble(),
      prevAvgScore.toDouble(),
      isAllTime: isAllTime,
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

  String _calculateTrend(
    double current,
    double previous, {
    bool isAllTime = false,
  }) {
    // Without a non-zero prior-period baseline (or in All Time), return neutral +0%
    // rather than fabricating +100% or dividing by zero.
    if (isAllTime || previous <= 0) {
      return '+0%';
    }
    final diff = current - previous;
    final percent = ((diff / previous) * 100).round();
    if (percent >= 0) {
      return '+$percent%';
    }
    return '$percent%';
  }

  /// Recent feedback list filtered by both period and module selection,
  /// containing only completed sessions sorted newest-first.
  List<ChatSessionItem> get filteredFeedbackSessions {
    final list = filteredPeriodSessions.toList();
    // Sort by latest session first
    list.sort((a, b) {
      final dateA = a.endTime ?? a.updatedAt;
      final dateB = b.endTime ?? b.updatedAt;
      final cmp = dateB.compareTo(dateA);
      if (cmp != 0) return cmp;
      return b.id.compareTo(a.id);
    });
    return list;
  }

  /// Count of items for each module filter among completed sessions in the selected period
  int get allFeedbackCount => periodSessions.length;
  int get englishConversationCount => periodSessions
      .where((s) => s.module == PracticeModule.englishConversation)
      .length;
  int get mockInterviewCount => periodSessions
      .where((s) => s.module == PracticeModule.mockInterview)
      .length;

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
        'canContinueSession': false,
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
