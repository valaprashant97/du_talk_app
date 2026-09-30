import 'package:contribution_heatmap/contribution_heatmap.dart';
import 'package:get/get.dart';
import '../../home/controllers/home_controller.dart';
import '../models/profile_model.dart';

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

  /// Dynamic 12-month window: today is maxDate, 364 days ago is minDate
  DateTime get maxDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  DateTime get minDate {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day).subtract(const Duration(days: 364));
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
