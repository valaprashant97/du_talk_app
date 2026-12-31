import 'dart:io' show Platform;
import 'package:contribution_heatmap/contribution_heatmap.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../widgets/first_time_profile_setup_dialog.dart';
import '../../../data/database/app_database.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/models/chat_session_item.dart';
import '../../home/controllers/home_controller.dart';
import '../../progress/controllers/progress_controller.dart';
import '../../../core/utils/profile_validator.dart';
import '../models/profile_model.dart';

/// Aggregated activity summary for a single calendar day
class DailyActivitySummary {
  final DateTime date;
  final int totalCount;
  final int englishCount;
  final int interviewCount;
  final List<ChatSessionItem> sessions;

  const DailyActivitySummary({
    required this.date,
    required this.totalCount,
    required this.englishCount,
    required this.interviewCount,
    this.sessions = const [],
  });

  bool get hasActivity => totalCount > 0;
}

class ProfileController extends GetxController {
  static ProfileController get to => Get.find<ProfileController>();

  final Rx<ProfileModel> profile = const ProfileModel(
    firstName: 'Student',
    lastName: 'User',
    programme: 'Not Specified',
    enrollmentNo: 'Not Set',
    semester: '-',
    batch: '-',
    rollNo: '-',
    email: '',
  ).obs;

  String get screenTitle => 'Profile';
  String get screenSubtitle => 'Student information & academic profile';

  String get firstName => profile.value.firstName;
  String get lastName => profile.value.lastName;
  String get fullName => profile.value.fullName;
  String get programme => profile.value.programme;
  String get enrollmentNo => profile.value.enrollmentNo;
  String get semester => profile.value.semester;
  String get batch => profile.value.batch;
  String get rollNo => profile.value.rollNo;
  String get email => profile.value.email;
  String get initials => profile.value.initials;

  // --- HEATMAP STATE & CALCULATIONS ---
  final Rxn<DateTime> selectedDate = Rxn<DateTime>();
  final RxInt selectedCount = 0.obs;

  /// All practice sessions loaded from SQLite database
  final RxList<ChatSessionItem> sessions = <ChatSessionItem>[].obs;

  /// Map of UTC date (year, month, day) to daily activity summary
  final RxMap<DateTime, DailyActivitySummary> dailyActivityMap =
      <DateTime, DailyActivitySummary>{}.obs;

  final RxBool isLoadingSessions = false.obs;
  final RxBool isProfileCheckComplete = false.obs;
  final RxBool requiresInitialSetup = false.obs;
  final RxBool isSavingInitialProfile = false.obs;
  Future<void>? _profileLoadFuture;
  Future<void>? get profileLoadFuture => _profileLoadFuture;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void onInit() {
    super.onInit();
    _profileLoadFuture = _loadProfileFromDb();
    loadSessionsFromDatabase();

    // Dynamically update the heatmap whenever sessions in HomeController change
    if (Get.isRegistered<HomeController>()) {
      ever(HomeController.to.recentChats, (_) {
        loadSessionsFromDatabase();
      });
    }
  }

  /// Asynchronously loads stored profile from SQLite database.
  Future<void> _loadProfileFromDb() async {
    await loadProfileFromDatabase();
  }

  /// Public accessor to reload profile from SQLite database at any time.
  Future<void> loadProfileFromDatabase() async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) {
      isProfileCheckComplete.value = true;
      return;
    }
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final loaded = await AppDatabase.instance.userProfileDao.getProfile();
      if (loaded != null) {
        profile.value = loaded;
      }
      requiresInitialSetup.value =
          !ProfileValidator.isProfileComplete(profile.value);
    } catch (e) {
      debugPrint('[ProfileController] Note loading profile from SQLite: $e');
      requiresInitialSetup.value =
          !ProfileValidator.isProfileComplete(profile.value);
    } finally {
      isProfileCheckComplete.value = true;
    }
  }

  /// Validates, saves, and unlocks the main app on first-time profile setup.
  Future<bool> saveInitialProfile(ProfileModel updated) async {
    if (!ProfileValidator.isProfileComplete(updated)) {
      return false;
    }
    isSavingInitialProfile.value = true;
    try {
      profile.value = updated;
      if (!_isTestEnv || AppDatabase.instance.isInitialized) {
        if (!AppDatabase.instance.isInitialized) {
          await AppDatabase.instance.init();
        }
        await AppDatabase.instance.userProfileDao.insertOrUpdateProfile(updated);
      }
      requiresInitialSetup.value = false;
      isProfileCheckComplete.value = true;
      return true;
    } catch (e) {
      debugPrint('[ProfileController] Error saving initial profile to SQLite: $e');
      AppSnackbar.show('Could not save profile to local database. Please retry.');
      return false;
    } finally {
      isSavingInitialProfile.value = false;
    }
  }

  /// Updates profile in memory and persists change to SQLite.
  Future<void> updateProfile(ProfileModel updated) async {
    if (_profileLoadFuture != null) {
      await _profileLoadFuture;
    }
    profile.value = updated;
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      await AppDatabase.instance.userProfileDao.insertOrUpdateProfile(updated);
    } catch (e) {
      debugPrint('[ProfileController] Note updating profile in SQLite: $e');
    }
  }

  /// Connects directly to SQLite to load practice sessions and build activity heatmap
  Future<void> loadSessionsFromDatabase() async {
    if (_isTestEnv && !AppDatabase.instance.isInitialized) {
      // In isolated widget tests without an initialized SQLite instance, fall back to HomeController
      if (Get.isRegistered<HomeController>()) {
        sessions.assignAll(HomeController.to.recentChats);
        _rebuildActivityMap();
      }
      return;
    }

    isLoadingSessions.value = true;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final dbSessions =
          await AppDatabase.instance.chatSessionDao.getAllSessions();
      sessions.assignAll(dbSessions);
      _rebuildActivityMap();
    } catch (e) {
      debugPrint('[ProfileController] Error loading sessions from SQLite: $e');
    } finally {
      isLoadingSessions.value = false;
    }
  }

  /// Returns true only for genuinely ended, evaluated sessions.
  static bool isCompletedSessionForActivity(ChatSessionItem s) {
    if (s.endTime == null) return false;
    return ProgressController.isValidCompletedSession(s);
  }

  /// Rebuilds the daily activity map from unique completed sessions,
  /// keyed by their actual completion date (`endTime`).
  void _rebuildActivityMap() {
    final Map<String, ChatSessionItem> uniqueCompletedById = {};
    for (final session in sessions) {
      if (_isDummySession(session)) continue;
      if (!isCompletedSessionForActivity(session)) continue;

      final existing = uniqueCompletedById[session.id];
      if (existing == null) {
        uniqueCompletedById[session.id] = session;
      } else {
        final existingDate = existing.endTime ?? existing.updatedAt;
        final candidateDate = session.endTime ?? session.updatedAt;
        if (!candidateDate.isBefore(existingDate)) {
          uniqueCompletedById[session.id] = session;
        }
      }
    }

    final Map<DateTime, List<ChatSessionItem>> grouped = {};
    final now = DateTime.now();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);
    final minUtc = DateTime.utc(minDate.year, minDate.month, minDate.day);
    final maxUtc = DateTime.utc(maxDate.year, maxDate.month, maxDate.day);

    for (final session in uniqueCompletedById.values) {
      final completionLocal = (session.endTime ?? session.updatedAt).toLocal();
      final dateKey = DateTime.utc(
        completionLocal.year,
        completionLocal.month,
        completionLocal.day,
      );

      // Only include within the current calendar year range
      if (dateKey.isBefore(minUtc) || dateKey.isAfter(maxUtc)) continue;

      // Future dates cannot have real completed practice sessions
      if (dateKey.isAfter(todayUtc)) continue;

      grouped.putIfAbsent(dateKey, () => []).add(session);
    }

    final Map<DateTime, DailyActivitySummary> summaries = {};
    for (final entry in grouped.entries) {
      int english = 0;
      int interview = 0;
      for (final s in entry.value) {
        if (s.module == PracticeModule.englishConversation) {
          english++;
        } else if (s.module == PracticeModule.mockInterview) {
          interview++;
        }
      }

      summaries[entry.key] = DailyActivitySummary(
        date: entry.key,
        totalCount: entry.value.length,
        englishCount: english,
        interviewCount: interview,
        sessions: List.unmodifiable(entry.value),
      );
    }

    dailyActivityMap.assignAll(summaries);
  }

  bool _isDummySession(ChatSessionItem s) {
    final id = s.id.toLowerCase();
    return id == 'chat_1' ||
        id == 'chat_2' ||
        id == 'chat_3' ||
        id == 'chat_4' ||
        id == 'chat_5';
  }

  /// Dynamically updates the heatmap immediately when a session finishes.
  void onSessionCompleted(ChatSessionItem session) {
    sessions.removeWhere((s) => s.id == session.id);
    sessions.insert(0, session);
    _rebuildActivityMap();
    loadSessionsFromDatabase();
  }

  /// Reloads sessions and profile from database.
  Future<void> reloadSessionsFromDatabase() async {
    await loadSessionsFromDatabase();
  }

  /// Reloads profile from SQLite database.
  Future<void> reloadProfileFromDatabase() async {
    await _loadProfileFromDb();
  }

  /// Retrieves the daily activity summary for a specific calendar date.
  DailyActivitySummary getDailySummary(DateTime date) {
    final dateKey = DateTime.utc(date.year, date.month, date.day);
    return dailyActivityMap[dateKey] ??
        DailyActivitySummary(
          date: dateKey,
          totalCount: 0,
          englishCount: 0,
          interviewCount: 0,
        );
  }

  /// Full calendar year: January 1 to December 31
  DateTime get maxDate {
    final now = DateTime.now();
    return DateTime(now.year, 12, 31);
  }

  DateTime get minDate {
    final now = DateTime.now();
    return DateTime(now.year, 1, 1);
  }

  /// Calculates contribution entries for the heatmap painter
  List<ContributionEntry> get contributionEntries {
    return dailyActivityMap.values
        .map((summary) => ContributionEntry(summary.date, summary.totalCount))
        .toList();
  }

  /// Total number of practice activities in the current calendar year
  int get totalContributions {
    return dailyActivityMap.values.fold<int>(0, (sum, s) => sum + s.totalCount);
  }

  /// Count of unique active days with at least 1 completed practice session
  int get activeDaysCount {
    return dailyActivityMap.values.where((s) => s.totalCount > 0).length;
  }

  /// Total English Conversation sessions completed this year
  int get englishSessionsCount {
    return dailyActivityMap.values
        .fold<int>(0, (sum, s) => sum + s.englishCount);
  }

  /// Total Mock Interview sessions completed this year
  int get mockInterviewSessionsCount {
    return dailyActivityMap.values
        .fold<int>(0, (sum, s) => sum + s.interviewCount);
  }

  void onCellTapped(DateTime date, int count) {
    selectedDate.value = date;
    selectedCount.value = count;
  }

  void clearSelection() {
    selectedDate.value = null;
    selectedCount.value = 0;
  }

  String formatDate(DateTime date) {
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
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }

  /// Opens the unified Students Profile form dialog in edit mode.
  void openEditProfileDialog() {
    Get.dialog(
      const FirstTimeProfileSetupDialog(isOnboarding: false),
      barrierDismissible: true,
      barrierColor: Colors.transparent,
    );
  }
}
