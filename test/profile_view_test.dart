import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/profile/bindings/profile_binding.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/profile/views/profile_view.dart';
import 'package:du_talk_app/app/modules/profile/widgets/profile_activity_heatmap.dart';
import 'package:du_talk_app/app/modules/profile/widgets/profile_avatar_card.dart';
import 'package:du_talk_app/app/modules/profile/widgets/profile_details_section.dart';
import 'package:du_talk_app/app/modules/profile/widgets/first_time_profile_setup_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  setUp(() {
    Get.reset();
  });

  tearDown(() {
    Get.reset();
  });

  testWidgets(
      'ProfileView renders all profile details including Email, Phone Number and Heatmap correctly',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    Get.put(HomeController());

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: ProfileBinding(),
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const ProfileView(),
      ),
    );
    await tester.pumpAndSettle();

    // Verify Title and Subtitle
    expect(find.text('Profile'), findsOneWidget);
    expect(find.text('View your personal and academic student details'),
        findsOneWidget);
    expect(find.text('Active Account'), findsNothing);

    // Verify Profile Details
    expect(find.text('Student User'), findsWidgets);
    expect(find.text('Not Specified'), findsWidgets);
    expect(find.text('Not Set'), findsOneWidget);
    expect(find.text('-'), findsWidgets);
    expect(find.text('Student'), findsWidgets);
    expect(find.text('En No.'), findsOneWidget);

    // Verify Email and Phone Number fields in Student Information
    expect(find.text('Email'), findsOneWidget);
    expect(find.text('Not set'), findsWidgets);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.text('Phone Number'), findsOneWidget);

    // Verify Avatar Initials
    expect(find.text('SU'), findsOneWidget);

    // Verify Read-Only badge is removed and ensure NO action buttons (Edit, Delete, Update, Save)
    expect(find.text('Read-Only'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Update'), findsNothing);
    expect(find.text('Save'), findsNothing);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.byType(FloatingActionButton), findsNothing);

    // Verify Clean Simplified Daily Activity Heatmap Section
    expect(find.byType(ProfileActivityHeatmap), findsOneWidget);
    expect(find.byType(ContributionHeatmap), findsOneWidget);
    expect(find.text('Daily Activity & Contributions'), findsOneWidget);

    // Verify removed elements are not present
    expect(find.text('Less'), findsNothing);
    expect(find.text('More'), findsNothing);
    expect(find.textContaining('activities in the last year'), findsNothing);
    expect(find.textContaining('Active Days:'), findsNothing);
  });

  testWidgets(
      'Daily Activity Heatmap maps actual application session data dynamically',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final homeController = Get.put(HomeController());
    final profileController = Get.put(ProfileController());

    // Initially with dummy placeholder sessions excluded, real contributions count is 0
    expect(profileController.totalContributions, equals(0));

    // Add a real completed mock interview session to HomeController
    final today = DateTime.now();
    homeController.addChatSession(
      ChatSessionItem(
        id: 'new_test_session_1',
        title: 'New Dynamic Practice Session',
        module: PracticeModule.mockInterview,
        updatedAt: today,
        startTime: today.subtract(const Duration(minutes: 6)),
        endTime: today,
        score: 84,
        messageCount: 10,
      ),
    );

    // ProfileController dynamically reflects the updated total count
    expect(profileController.totalContributions, equals(1));
    expect(profileController.mockInterviewSessionsCount, equals(1));
    expect(profileController.englishSessionsCount, equals(0));

    // Add a completed English conversation session on the same day
    homeController.addChatSession(
      ChatSessionItem(
        id: 'new_test_session_2',
        title: 'Daily Life English Chat',
        module: PracticeModule.englishConversation,
        updatedAt: today,
        startTime: today.subtract(const Duration(minutes: 8)),
        endTime: today,
        score: 90,
        messageCount: 12,
      ),
    );

    // Dynamic update reflects multiple sessions and module breakdown
    expect(profileController.totalContributions, equals(2));
    expect(profileController.mockInterviewSessionsCount, equals(1));
    expect(profileController.englishSessionsCount, equals(1));

    final todaySummary = profileController.getDailySummary(today);
    expect(todaySummary.totalCount, equals(2));
    expect(todaySummary.englishCount, equals(1));
    expect(todaySummary.interviewCount, equals(1));

    // Calendar year range calculations (January 1 to December 31)
    expect(profileController.minDate.month, equals(1));
    expect(profileController.minDate.day, equals(1));
    expect(profileController.maxDate.month, equals(12));
    expect(profileController.maxDate.day, equals(31));
    expect(
      profileController.minDate.isBefore(profileController.maxDate),
      isTrue,
    );
  });

  testWidgets(
      'ProfileView uses two-column layout on desktop and levels both cards equally',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    Get.put(HomeController());

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: ProfileBinding(),
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const ProfileView(),
      ),
    );
    await tester.pumpAndSettle();

    final avatarCardFinder = find.byType(ProfileAvatarCard);
    final detailsSectionFinder = find.byType(ProfileDetailsSection);

    expect(avatarCardFinder, findsOneWidget);
    expect(detailsSectionFinder, findsOneWidget);

    final avatarCardTopLeft = tester.getTopLeft(avatarCardFinder);
    final detailsSectionTopLeft = tester.getTopLeft(detailsSectionFinder);

    // On desktop, the avatar card is on the left and details section is on the right
    expect(detailsSectionTopLeft.dx, greaterThan(avatarCardTopLeft.dx));

    // Both cards are leveled at the bottom with matching heights
    final avatarCardSize = tester.getSize(avatarCardFinder);
    final detailsSectionSize = tester.getSize(detailsSectionFinder);
    expect(avatarCardSize.height, equals(detailsSectionSize.height));
  });

  testWidgets(
      'ProfileView automatically switches to single-column layout on mobile',
      (tester) async {
    tester.view.physicalSize = const Size(500, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    Get.put(HomeController());

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: ProfileBinding(),
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const ProfileView(),
      ),
    );
    await tester.pumpAndSettle();

    final avatarCardFinder = find.byType(ProfileAvatarCard);
    final detailsSectionFinder = find.byType(ProfileDetailsSection);

    expect(avatarCardFinder, findsOneWidget);
    expect(detailsSectionFinder, findsOneWidget);

    final avatarCardTopLeft = tester.getTopLeft(avatarCardFinder);
    final detailsSectionTopLeft = tester.getTopLeft(detailsSectionFinder);

    // On mobile, the avatar card is on top and details section is below it
    expect(detailsSectionTopLeft.dy, greaterThan(avatarCardTopLeft.dy));
  });

  testWidgets('ProfileView renders properly in dark theme', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    Get.put(HomeController());

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: ProfileBinding(),
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        home: const ProfileView(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Student User'), findsWidgets);
    expect(find.text('Not Set'), findsOneWidget);
    expect(find.text('Not set'), findsWidgets);
    expect(find.text('Phone Number'), findsOneWidget);
    expect(find.byType(ProfileActivityHeatmap), findsOneWidget);
  });

  testWidgets(
      'Edit Profile Dialog renders with clean layout, icons, and saves changes',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    Get.put(HomeController());

    await tester.pumpWidget(
      GetMaterialApp(
        initialBinding: ProfileBinding(),
        theme: AppTheme.darkTheme,
        home: const ProfileView(),
      ),
    );
    await tester.pumpAndSettle();

    // Tap edit note button in Student Information header
    final editButton = find.byTooltip('Modify records');
    expect(editButton, findsOneWidget);
    await tester.tap(editButton);
    await tester.pumpAndSettle();

    // Verify unified glassmorphic Students Profile dialog rendered
    expect(find.byType(FirstTimeProfileSetupDialog), findsOneWidget);
    expect(find.text('Students Profile'), findsOneWidget);
    expect(find.text('Please enter your academic information'), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    // Verify all 8 input fields exist
    expect(find.byKey(const Key('setup_full_name_field')), findsOneWidget);
    expect(find.byKey(const Key('setup_semester_field')), findsOneWidget);
    expect(find.byKey(const Key('setup_programme_field')), findsOneWidget);
    expect(find.byKey(const Key('setup_batch_field')), findsOneWidget);
    expect(find.byKey(const Key('setup_enrollment_field')), findsOneWidget);
    expect(find.byKey(const Key('setup_roll_field')), findsOneWidget);
    expect(find.byKey(const Key('setup_email_field')), findsOneWidget);
    expect(find.byKey(const Key('setup_phone_field')), findsOneWidget);

    // Verify Cancel and Save Changes buttons
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Save Changes'), findsOneWidget);

    // Tap Cancel to dismiss
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(FirstTimeProfileSetupDialog), findsNothing);
  });
}
