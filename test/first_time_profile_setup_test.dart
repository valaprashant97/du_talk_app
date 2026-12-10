import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:du_talk_app/app/core/constants/app_constants.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/core/utils/profile_validator.dart';
import 'package:du_talk_app/app/data/database/app_database.dart';
import 'package:du_talk_app/app/modules/home/bindings/home_binding.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/home/views/home_view.dart';
import 'package:du_talk_app/app/modules/home/widgets/desktop_sidebar.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/profile/models/profile_model.dart';
import 'package:du_talk_app/app/modules/profile/widgets/first_time_profile_setup_dialog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    Get.testMode = true;
    Get.reset();
    await AppDatabase.instance.close();
  });

  tearDown(() async {
    Get.reset();
    await AppDatabase.instance.close();
  });

  group('ProfileValidator.isProfileComplete', () {
    test('rejects default placeholder values and incomplete profiles', () {
      expect(ProfileValidator.isProfileComplete(ProfileModel.defaultProfile), isFalse);

      const complete = ProfileModel(
        fullName: 'Aarav Mehta',
        semester: '6',
        programme: 'B.Tech (CSE)',
        batch: '2022-2026',
        enrollmentNo: '22010101045',
        rollNo: '45',
        email: 'aarav.mehta@university.edu',
        phoneNumber: '+91 9876543210',
      );
      expect(ProfileValidator.isProfileComplete(complete), isTrue);
      expect(
        ProfileValidator.isProfileComplete(complete.copyWith(phoneNumber: '')),
        isFalse,
      );
      expect(
        ProfileValidator.isProfileComplete(complete.copyWith(email: 'bad-email')),
        isFalse,
      );
      expect(
        ProfileValidator.isProfileComplete(complete.copyWith(semester: '-')),
        isFalse,
      );
      expect(
        ProfileValidator.isProfileComplete(
          complete.copyWith(programme: 'Not Specified'),
        ),
        isFalse,
      );
      expect(
        ProfileValidator.isProfileComplete(
          complete.copyWith(enrollmentNo: 'Not Set'),
        ),
        isFalse,
      );
    });
  });

  group('First-Time Student Profile Setup Flow', () {
    Future<void> pumpAppWithDb(
      WidgetTester tester, {
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      tester.view.physicalSize = const Size(1280, 820);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeMode,
          initialBinding: HomeBinding(),
          home: const HomeView(),
        ),
      );
      // Let sqflite_common_ffi isolate queries complete in real async zone
      await tester.runAsync(() async {
        await ProfileController.to.profileLoadFuture;
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
    }

    testWidgets(
      'blocks main app on first launch, validates mandatory fields, saves to SQLite, and skips on subsequent launch',
      (tester) async {
        await tester.runAsync(() => AppDatabase.instance.init(inMemory: true));

        // 1. First launch -> glassmorphic blurred full-screen non-dismissible dialog overlays underlying app
        await pumpAppWithDb(tester);
        expect(find.byType(FirstTimeProfileSetupDialog), findsOneWidget);
        expect(find.byType(BackdropFilter), findsWidgets);
        expect(find.byType(DesktopSidebar), findsOneWidget);
        expect(find.byKey(const Key('close_profile_edit_button')), findsNothing);
        expect(find.byKey(const Key('cancel_profile_edit_button')), findsNothing);

        // Underlying sidebar cannot be interacted with while onboarding is active
        await tester.tap(find.text('Profile'), warnIfMissed: false);
        await tester.pump();
        expect(HomeController.to.selectedTab.value, equals(SidebarTab.sessions));

        // Pressing Escape must NOT dismiss the dialog
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(find.byType(FirstTimeProfileSetupDialog), findsOneWidget);

        // 2. Submitting empty form shows validation errors and stays blocked
        await tester.ensureVisible(
          find.byKey(const Key('save_and_continue_button')),
        );
        await tester.tap(find.byKey(const Key('save_and_continue_button')));
        await tester.pump();

        expect(find.text('Full Name is required.'), findsOneWidget);
        expect(find.text('Semester is required.'), findsOneWidget);
        expect(find.text('Programme / Course is required.'), findsOneWidget);
        expect(find.text('Batch is required.'), findsOneWidget);
        expect(find.text('Enrollment Number is required.'), findsOneWidget);
        expect(find.text('Roll Number is required.'), findsOneWidget);
        expect(find.text('Email Address is required.'), findsOneWidget);
        expect(find.text('Phone Number is required.'), findsOneWidget);
        expect(find.byType(FirstTimeProfileSetupDialog), findsOneWidget);

        // 3. Fill all 8 fields with valid details and tap Save & Continue
        await tester.enterText(
          find.byKey(const Key('setup_full_name_field')),
          'Riya Sharma',
        );
        await tester.enterText(
          find.byKey(const Key('setup_semester_field')),
          '6',
        );
        await tester.enterText(
          find.byKey(const Key('setup_programme_field')),
          'B.Tech (CSE)',
        );
        await tester.enterText(
          find.byKey(const Key('setup_batch_field')),
          '2022-2026',
        );
        await tester.enterText(
          find.byKey(const Key('setup_enrollment_field')),
          '22010101088',
        );
        await tester.enterText(
          find.byKey(const Key('setup_roll_field')),
          '88',
        );
        await tester.enterText(
          find.byKey(const Key('setup_email_field')),
          'riya.sharma@university.edu',
        );
        await tester.enterText(
          find.byKey(const Key('setup_phone_field')),
          '+91 9876543210',
        );

        await tester.ensureVisible(
          find.byKey(const Key('save_and_continue_button')),
        );
        await tester.tap(find.byKey(const Key('save_and_continue_button')));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        // Main app is unlocked and dialog is gone
        expect(find.byType(FirstTimeProfileSetupDialog), findsNothing);
        expect(find.byType(DesktopSidebar), findsOneWidget);

        // Persisted in SQLite database
        final persisted = await tester.runAsync(
          () => AppDatabase.instance.userProfileDao.getProfile(),
        );
        expect(persisted, isNotNull);
        expect(persisted!.fullName, equals('Riya Sharma'));
        expect(persisted.semester, equals('6'));
        expect(persisted.programme, equals('B.Tech (CSE)'));
        expect(persisted.batch, equals('2022-2026'));
        expect(persisted.enrollmentNo, equals('22010101088'));
        expect(persisted.rollNo, equals('88'));
        expect(persisted.email, equals('riya.sharma@university.edu'));
        expect(persisted.phoneNumber, equals('+91 9876543210'));

        // Profile tab shows the saved details & opens the SAME unified form for editing
        await tester.tap(find.text('Profile'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.text('Riya Sharma'), findsWidgets);
        expect(find.text('22010101088'), findsOneWidget);
        expect(find.text('riya.sharma@university.edu'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.edit_note_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byType(FirstTimeProfileSetupDialog), findsOneWidget);
        expect(find.text('Save Changes'), findsOneWidget);
        expect(find.byKey(const Key('close_profile_edit_button')), findsOneWidget);
        expect(find.byKey(const Key('cancel_profile_edit_button')), findsOneWidget);

        // Pre-filled values & update existing SQLite record without duplicates
        await tester.enterText(
          find.byKey(const Key('setup_full_name_field')),
          'Riya Mehta',
        );
        await tester.ensureVisible(
          find.byKey(const Key('save_and_continue_button')),
        );
        await tester.tap(find.byKey(const Key('save_and_continue_button')));
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump(const Duration(seconds: 4));

        expect(find.byType(FirstTimeProfileSetupDialog), findsNothing);
        expect(find.text('Riya Mehta'), findsWidgets);

        final rowCount = await tester.runAsync(() async {
          final rows = await AppDatabase.instance.db.query('user_profile');
          return rows.length;
        });
        expect(rowCount, equals(1));

        // 4. Subsequent launch -> skips dialog when profile already exists in SQLite
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        Get.reset();
        await pumpAppWithDb(tester);
        expect(find.byType(FirstTimeProfileSetupDialog), findsNothing);
        expect(find.byType(DesktopSidebar), findsOneWidget);
        expect(ProfileController.to.fullName, equals('Riya Mehta'));
      },
    );

    testWidgets('renders cleanly in Dark theme and stacks < 600px', (tester) async {
      await tester.runAsync(() => AppDatabase.instance.init(inMemory: true));
      await pumpAppWithDb(tester, themeMode: ThemeMode.dark);
      expect(find.byType(FirstTimeProfileSetupDialog), findsOneWidget);
      expect(find.text('Students Profile'), findsOneWidget);
      expect(
        find.text('Please enter your academic information'),
        findsOneWidget,
      );
      expect(find.text('Save & Continue'), findsOneWidget);

      // Verify equal 50/50 columns on wide layout
      final nameWidth =
          tester.getSize(find.byKey(const Key('setup_full_name_field'))).width;
      final semWidth =
          tester.getSize(find.byKey(const Key('setup_semester_field'))).width;
      expect((nameWidth - semWidth).abs(), lessThan(0.5));

      // Verify single-column stacking below 600px card width
      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: ThemeMode.dark,
          home: const Center(
            child: SizedBox(
              width: 520,
              height: 900,
              child: FirstTimeProfileSetupDialog(isOnboarding: true),
            ),
          ),
        ),
      );
      await tester.pump();
      final nameTop =
          tester.getTopLeft(find.byKey(const Key('setup_full_name_field'))).dy;
      final semTop =
          tester.getTopLeft(find.byKey(const Key('setup_semester_field'))).dy;
      expect(semTop, greaterThan(nameTop));
    });
  });
}
