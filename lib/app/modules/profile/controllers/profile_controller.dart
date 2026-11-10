import 'dart:io' show Platform;
import 'package:contribution_heatmap/contribution_heatmap.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/database/app_database.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/models/chat_session_item.dart';
import '../../home/controllers/home_controller.dart';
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
    fullName: 'Student User',
    programme: 'Not Specified',
    enrollmentNo: 'Not Set',
    semester: '-',
    batch: '-',
    rollNo: '-',
    email: '',
    phoneNumber: '',
  ).obs;

  String get screenTitle => 'Profile';
  String get screenSubtitle => 'Student information & academic profile';

  String get fullName => profile.value.fullName;
  String get programme => profile.value.programme;
  String get enrollmentNo => profile.value.enrollmentNo;
  String get semester => profile.value.semester;
  String get batch => profile.value.batch;
  String get rollNo => profile.value.rollNo;
  String get email => profile.value.email;
  String get phoneNumber => profile.value.phoneNumber;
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
    if (_isTestEnv && !AppDatabase.instance.isInitialized) return;
    try {
      if (!AppDatabase.instance.isInitialized) {
        await AppDatabase.instance.init();
      }
      final loaded = await AppDatabase.instance.userProfileDao.getProfile();
      if (loaded != null) {
        final name = loaded.fullName.toLowerCase();
        final isLegacy = name.contains('prashant') ||
            name.contains('vala') ||
            loaded.enrollmentNo == '24010101294';
        if (isLegacy) {
          const sanitized = ProfileModel();
          profile.value = sanitized;
          await AppDatabase.instance.userProfileDao.insertOrUpdateProfile(sanitized);
        } else {
          profile.value = loaded;
        }
      }
    } catch (e) {
      debugPrint('[ProfileController] Note loading profile from SQLite: $e');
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

  /// Rebuilds the daily activity map from the loaded sessions.
  void _rebuildActivityMap() {
    final Map<DateTime, List<ChatSessionItem>> grouped = {};
    final now = DateTime.now();
    final todayUtc = DateTime.utc(now.year, now.month, now.day);
    final minUtc = DateTime.utc(minDate.year, minDate.month, minDate.day);
    final maxUtc = DateTime.utc(maxDate.year, maxDate.month, maxDate.day);

    for (final session in sessions) {
      // Filter out any static / placeholder dummy sessions
      if (_isDummySession(session)) continue;

      final local = session.updatedAt.toLocal();
      final dateKey = DateTime.utc(local.year, local.month, local.day);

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

  /// Opens dialog to modify student profile information.
  void openEditProfileDialog() {
    final current = profile.value;
    final nameCtrl = TextEditingController(text: current.fullName == 'Student User' ? '' : current.fullName);
    final progCtrl = TextEditingController(text: current.programme == 'Not Specified' ? '' : current.programme);
    final semCtrl = TextEditingController(text: current.semester == '-' ? '' : current.semester);
    final batchCtrl = TextEditingController(text: current.batch == '-' ? '' : current.batch);
    final enCtrl = TextEditingController(text: current.enrollmentNo == 'Not Set' ? '' : current.enrollmentNo);
    final rollCtrl = TextEditingController(text: current.rollNo == '-' ? '' : current.rollNo);
    final emailCtrl = TextEditingController(text: current.email);
    final phoneCtrl = TextEditingController(text: current.phoneNumber);

    final context = Get.context;
    final isDark = context != null ? AppColors.isDark(context) : false;

    final cardBg = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final inputFillColor = isDark ? AppColors.darkCard : AppColors.lightCard;
    final iconColor = isDark ? AppColors.primaryLight : AppColors.primary;

    InputDecoration buildDecoration({
      required String label,
      required IconData icon,
    }) {
      return InputDecoration(
        labelText: label,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: secondaryTextColor,
        ),
        prefixIcon: Icon(
          icon,
          size: 19,
          color: iconColor,
        ),
        filled: true,
        fillColor: inputFillColor,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(
            color: isDark ? AppColors.primaryLight : AppColors.primary,
            width: 1.5,
          ),
        ),
      );
    }

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
          side: BorderSide(color: borderColor, width: 1),
        ),
        backgroundColor: cardBg,
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Dialog Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 12, 14),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: (isDark
                                ? AppColors.primaryLight
                                : AppColors.primary)
                            .withValues(alpha: isDark ? 0.15 : 0.08),
                        borderRadius:
                            BorderRadius.circular(AppSpacing.radiusSm),
                        border: Border.all(
                          color: (isDark
                                  ? AppColors.primaryLight
                                  : AppColors.primary)
                              .withValues(alpha: isDark ? 0.3 : 0.15),
                          width: 1,
                        ),
                      ),
                      child: Icon(
                        Icons.badge_outlined,
                        color:
                            isDark ? AppColors.primaryLight : AppColors.primary,
                        size: 20,
                      ),
                    ),
                    AppSpacing.w12,
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Student Academic Profile',
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w700,
                              color: primaryTextColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Modify academic records and student identification.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.close_rounded,
                        color: secondaryTextColor,
                        size: 20,
                      ),
                      tooltip: 'Close',
                      onPressed: () => Get.back(),
                    ),
                  ],
                ),
              ),

              Divider(height: 1, thickness: 1, color: borderColor),

              // Dialog Form Inputs
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 18,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Full Name
                      TextField(
                        controller: nameCtrl,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: primaryTextColor,
                        ),
                        decoration: buildDecoration(
                          label: 'Full Name',
                          icon: Icons.person_outline_rounded,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Programme & Semester
                      Row(
                        children: [
                          Expanded(
                            flex: 2,
                            child: TextField(
                              controller: progCtrl,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: primaryTextColor,
                              ),
                              decoration: buildDecoration(
                                label: 'Programme',
                                icon: Icons.school_outlined,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            flex: 1,
                            child: TextField(
                              controller: semCtrl,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: primaryTextColor,
                              ),
                              decoration: buildDecoration(
                                label: 'Semester',
                                icon: Icons.auto_stories_outlined,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Batch & Roll No.
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: batchCtrl,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: primaryTextColor,
                              ),
                              decoration: buildDecoration(
                                label: 'Batch',
                                icon: Icons.group_work_outlined,
                              ),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: TextField(
                              controller: rollCtrl,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: primaryTextColor,
                              ),
                              decoration: buildDecoration(
                                label: 'Roll No',
                                icon: Icons.format_list_numbered_rounded,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Enrollment Number
                      TextField(
                        controller: enCtrl,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: primaryTextColor,
                        ),
                        decoration: buildDecoration(
                          label: 'Enrollment Number',
                          icon: Icons.badge_outlined,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Email Address
                      TextField(
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: primaryTextColor,
                        ),
                        decoration: buildDecoration(
                          label: 'Email Address',
                          icon: Icons.mail_outline_rounded,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // Phone Number
                      TextField(
                        controller: phoneCtrl,
                        keyboardType: TextInputType.phone,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: primaryTextColor,
                        ),
                        decoration: buildDecoration(
                          label: 'Phone Number',
                          icon: Icons.phone_outlined,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              Divider(height: 1, thickness: 1, color: borderColor),

              // Dialog Action Buttons
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Get.back(),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: secondaryTextColor,
                        side: BorderSide(color: borderColor, width: 1),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                      ),
                      child: const Text(
                        'Cancel',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    ElevatedButton.icon(
                      onPressed: () {
                        final nameErr = ProfileValidator.validateFullName(nameCtrl.text);
                        if (nameErr != null) {
                          Get.snackbar('Validation', nameErr, snackPosition: SnackPosition.BOTTOM);
                          return;
                        }
                        final progErr = ProfileValidator.validateProgramme(progCtrl.text);
                        if (progErr != null) {
                          Get.snackbar('Validation', progErr, snackPosition: SnackPosition.BOTTOM);
                          return;
                        }
                        final semErr = ProfileValidator.validateSemester(semCtrl.text);
                        if (semErr != null) {
                          Get.snackbar('Validation', semErr, snackPosition: SnackPosition.BOTTOM);
                          return;
                        }
                        final batchErr = ProfileValidator.validateBatch(batchCtrl.text);
                        if (batchErr != null) {
                          Get.snackbar('Validation', batchErr, snackPosition: SnackPosition.BOTTOM);
                          return;
                        }
                        final enErr = ProfileValidator.validateEnrollmentNo(enCtrl.text);
                        if (enErr != null) {
                          Get.snackbar('Validation', enErr, snackPosition: SnackPosition.BOTTOM);
                          return;
                        }
                        final rollErr = ProfileValidator.validateRollNo(rollCtrl.text);
                        if (rollErr != null) {
                          Get.snackbar('Validation', rollErr, snackPosition: SnackPosition.BOTTOM);
                          return;
                        }
                        final emailErr = ProfileValidator.validateEmail(emailCtrl.text);
                        if (emailErr != null) {
                          Get.snackbar('Validation', emailErr, snackPosition: SnackPosition.BOTTOM);
                          return;
                        }
                        final phoneErr = ProfileValidator.validatePhoneNumber(phoneCtrl.text);
                        if (phoneErr != null) {
                          Get.snackbar('Validation', phoneErr, snackPosition: SnackPosition.BOTTOM);
                          return;
                        }

                        final updated = ProfileModel(
                          fullName: nameCtrl.text.trim(),
                          programme: progCtrl.text.trim(),
                          semester: semCtrl.text.trim(),
                          batch: batchCtrl.text.trim(),
                          rollNo: rollCtrl.text.trim(),
                          enrollmentNo: enCtrl.text.trim(),
                          email: emailCtrl.text.trim(),
                          phoneNumber: phoneCtrl.text.trim(),
                        );
                        updateProfile(updated);
                        Get.back();
                        Get.snackbar(
                          'Profile',
                          'Academic profile updated successfully.',
                          snackPosition: SnackPosition.BOTTOM,
                        );
                      },
                      icon: const Icon(Icons.check_rounded, size: 18),
                      label: const Text(
                        'Confirm',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isDark
                            ? AppColors.darkActiveItemBg
                            : AppColors.primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        side: BorderSide(
                          color: isDark
                              ? AppColors.darkBorderSelected
                              : AppColors.primary,
                          width: 1,
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 11,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusSm),
                        ),
                      ),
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
