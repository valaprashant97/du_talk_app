import 'package:contribution_heatmap/contribution_heatmap.dart'
    hide ContributionHeatmap;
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
      'ProfileView renders all profile details and simplified Daily Activity Heatmap correctly',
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
    expect(find.text('Vala Prashant maheshbhai'), findsWidgets);
    expect(find.text('B. Tech (CSE)'), findsWidgets);
    expect(find.text('24010101294'), findsOneWidget);
    expect(find.text('5'), findsWidgets);
    expect(find.text('A13'), findsWidgets);
    expect(find.text('315'), findsWidgets);

    // Verify Avatar Initials
    expect(find.text('VP'), findsOneWidget);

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

  testWidgets('Daily Activity Heatmap maps actual application session data',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final homeController = Get.put(HomeController());
    final profileController = Get.put(ProfileController());

    // Initially HomeController has 5 recentChats
    expect(homeController.recentChats.length, equals(5));
    expect(profileController.totalContributions, equals(5));
    expect(profileController.contributionEntries.isNotEmpty, isTrue);

    // Add a new session to HomeController
    final today = DateTime.now();
    homeController.addChatSession(
      ChatSessionItem(
        id: 'new_test_session',
        title: 'New Dynamic Practice Session',
        module: PracticeModule.mockInterview,
        updatedAt: today,
      ),
    );

    // ProfileController dynamically reflects the updated total count
    expect(profileController.totalContributions, equals(6));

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

  testWidgets('ProfileView uses two-column layout on desktop', (tester) async {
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

    expect(find.text('Vala Prashant maheshbhai'), findsWidgets);
    expect(find.text('24010101294'), findsOneWidget);
    expect(find.byType(ProfileActivityHeatmap), findsOneWidget);
  });
}
