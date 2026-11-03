import 'dart:io' show Platform;
import 'package:contribution_heatmap/contribution_heatmap.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/database/app_database.dart';
import '../../home/controllers/home_controller.dart';
import '../models/profile_model.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';

class ProfileController extends GetxController {
  final Rx<ProfileModel> profile = const ProfileModel(
    fullName: 'Vala Prashant maheshbhai',
    programme: 'B. Tech (CSE)',
    enrollmentNo: '24010101294',
    semester: '5',
    batch: 'A13',
    rollNo: '315',
  ).obs;

  String get screenTitle => 'Profile';
  String get screenSubtitle => 'Student information & academic profile';

  String get fullName => profile.value.fullName;
  String get programme => profile.value.programme;
  String get enrollmentNo => profile.value.enrollmentNo;
  String get semester => profile.value.semester;
  String get batch => profile.value.batch;
  String get rollNo => profile.value.rollNo;
  String get initials => profile.value.initials;

  // --- HEATMAP STATE & CALCULATIONS ---
  final Rxn<DateTime> selectedDate = Rxn<DateTime>();
  final RxInt selectedCount = 0.obs;

  bool get _isTestEnv =>
      !kIsWeb && Platform.environment.containsKey('FLUTTER_TEST');

  @override
  void onInit() {
    super.onInit();
    _loadProfileFromDb();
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
        profile.value = loaded;
      }
    } catch (e) {
      debugPrint('[ProfileController] Note loading profile from SQLite: $e');
    }
  }

  /// Updates profile in memory and persists change to SQLite.
  Future<void> updateProfile(ProfileModel updated) async {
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

  /// Opens dialog to modify student profile information.
  void openEditProfileDialog() {
    final current = profile.value;
    final nameCtrl = TextEditingController(text: current.fullName);
    final progCtrl = TextEditingController(text: current.programme);
    final semCtrl = TextEditingController(text: current.semester);
    final batchCtrl = TextEditingController(text: current.batch);
    final enCtrl = TextEditingController(text: current.enrollmentNo);
    final rollCtrl = TextEditingController(text: current.rollNo);

    final context = Get.context;
    final isDark = context != null ? AppColors.isDark(context) : false;

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        ),
        backgroundColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.badge_outlined,
                        color: isDark ? AppColors.primaryLight : AppColors.primary,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Student Academic Profile',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: isDark
                              ? AppColors.darkTextPrimary
                              : AppColors.lightTextPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    'Modify academic records and student identification.',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.darkTextSecondary
                          : AppColors.lightTextSecondary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Full Name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextField(
                          controller: progCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Programme',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        flex: 1,
                        child: TextField(
                          controller: semCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Semester',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: batchCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Batch',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: TextField(
                          controller: rollCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Roll No',
                            border: OutlineInputBorder(),
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  TextField(
                    controller: enCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Enrollment Number',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Get.back(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      OutlinedButton(
                        onPressed: () {
                          final trimmedName = nameCtrl.text.trim();
                          if (trimmedName.isEmpty) {
                            Get.snackbar(
                              'Validation',
                              'Full Name cannot be empty.',
                              snackPosition: SnackPosition.BOTTOM,
                            );
                            return;
                          }
                          final updated = ProfileModel(
                            fullName: trimmedName,
                            programme: progCtrl.text.trim(),
                            semester: semCtrl.text.trim(),
                            batch: batchCtrl.text.trim(),
                            rollNo: rollCtrl.text.trim(),
                            enrollmentNo: enCtrl.text.trim(),
                          );
                          updateProfile(updated);
                          Get.back();
                          Get.snackbar(
                            'Profile',
                            'Academic profile updated successfully.',
                            snackPosition: SnackPosition.BOTTOM,
                          );
                        },
                        child: const Text('Confirm'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Reloads profile from SQLite database.
  Future<void> reloadProfileFromDatabase() async {
    await _loadProfileFromDb();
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

  /// Calculates actual contribution entries from the app's session data
  List<ContributionEntry> get contributionEntries {
    final Map<DateTime, int> countMap = {};

    if (Get.isRegistered<HomeController>()) {
      final homeController = Get.find<HomeController>();
      for (final chat in homeController.recentChats) {
        final dateKey = DateTime(
          chat.updatedAt.year,
          chat.updatedAt.month,
          chat.updatedAt.day,
        );
        // Only consider within the 12-month range
        if (!dateKey.isBefore(minDate) && !dateKey.isAfter(maxDate)) {
          countMap[dateKey] = (countMap[dateKey] ?? 0) + 1;
        }
      }
    }

    return countMap.entries
        .map((e) => ContributionEntry(e.key, e.value))
        .toList();
  }

  /// Total number of activities / sessions in the 12-month period
  int get totalContributions {
    return contributionEntries.fold<int>(0, (sum, entry) => sum + entry.count);
  }

  /// Count of unique active days
  int get activeDaysCount {
    return contributionEntries.where((e) => e.count > 0).length;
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
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${months[date.month - 1]} ${date.day}, ${date.year}';
  }
}
