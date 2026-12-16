import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/database/app_database.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/profile/models/profile_model.dart';
import 'package:du_talk_app/app/modules/review_feedback/controllers/review_feedback_controller.dart';
import 'package:du_talk_app/app/modules/review_feedback/views/review_feedback_view.dart';
import 'package:du_talk_app/app/services/report_pdf_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    Get.testMode = true;
    Get.reset();
  });

  tearDown(() async {
    Get.reset();
    if (AppDatabase.instance.isInitialized) {
      await AppDatabase.instance.close();
    }
  });

  group('ReportPdfService & ReviewFeedback Export Tests', () {
    test('Generates valid PDF bytes for Mock Interview, English Conversation, and Insufficient Data', () async {
      const profile = ProfileModel(
        fullName: 'Prashant Vala',
        programme: 'CSE',
        semester: '5',
        batch: '13',
        enrollmentNo: '24010101294',
        rollNo: '315',
        email: 'vala@gmail.com',
        phoneNumber: '9737467593',
      );

      final mockBytes = await ReportPdfService.buildReportPdfBytes(
        profile: profile,
        module: PracticeModule.mockInterview,
        sessionTitle: 'Software Engineer Mock',
        overallScore: 72,
        overallGrade: 'Needs Preparation',
        performanceSummary: 'Good communication; deepen technical examples.',
        durationText: '4m 56s',
        metrics: const [
          FeedbackMetric(
            title: 'Response Relevance',
            score: 11,
            maxScore: 15,
            icon: Icons.track_changes_rounded,
            status: 'Strong',
          ),
          FeedbackMetric(
            title: 'Communication Skills',
            score: 8,
            maxScore: 10,
            icon: Icons.forum_outlined,
            status: 'Strong',
          ),
        ],
        keyStrengths: const ['Clear speaking pace'],
        areasToImprove: const ['Add architecture trade-offs'],
        improvementTips: const ['Use STAR structure for behavioral answers'],
      );

      expect(mockBytes.length, greaterThan(500));
      expect(ascii.decode(mockBytes.take(5).toList()), equals('%PDF-'));

      // English Conversation + Insufficient Data + default/missing profile placeholders
      final engBytes = await ReportPdfService.buildReportPdfBytes(
        profile: ProfileModel.defaultProfile,
        module: PracticeModule.englishConversation,
        sessionTitle: 'Daily Life',
        overallScore: 0,
        overallGrade: 'Insufficient Data',
        performanceSummary: 'Insufficient conversation data to evaluate.',
        durationText: '0m 20s',
        metrics: const [],
        keyStrengths: const [],
        areasToImprove: const [],
        improvementTips: const [],
      );

      expect(engBytes.length, greaterThan(500));
      expect(ascii.decode(engBytes.take(5).toList()), equals('%PDF-'));
      expect(ReportPdfService.cleanProfileValue('Student User'), isNull);
      expect(ReportPdfService.cleanProfileValue('Not Set'), isNull);
      expect(ReportPdfService.cleanProfileValue('-'), isNull);
      expect(ReportPdfService.cleanProfileValue('Prashant Vala'), equals('Prashant Vala'));
    });

    test('buildShareSummaryText formats personalized summary and omits placeholder student names', () {
      const profile = ProfileModel(
        fullName: 'Prashant Vala',
        programme: 'CSE',
      );
      final withStudent = ReportPdfService.buildShareSummaryText(
        profile: profile,
        module: PracticeModule.mockInterview,
        sessionTitle: 'Software Engineer Mock',
        overallScore: 84,
        overallGrade: 'Strong',
        durationText: '6m 12s',
        keyStrengths: const ['Structured system design answers'],
      );
      expect(withStudent, contains('Prashant Vala (CSE)'));
      expect(withStudent, contains('84/100 (Strong)'));
      expect(withStudent, contains('Structured system design answers'));

      final withoutStudent = ReportPdfService.buildShareSummaryText(
        profile: ProfileModel.defaultProfile,
        module: PracticeModule.englishConversation,
        sessionTitle: 'Travel',
        overallScore: 76,
        overallGrade: 'Good',
        durationText: '4m 10s',
        keyStrengths: const [],
      );
      expect(withoutStudent, isNot(contains('Student User')));
      expect(withoutStudent, isNot(contains('Candidate:')));
      expect(withoutStudent, contains('Travel (English Conversation)'));
    });

    test('ReviewFeedbackController downloadPdfReport and shareReport fetch SQLite profile and write real PDFs', () async {
      AppDatabase.initializeFfiIfNeeded();
      final db = await AppDatabase.instance.init(inMemory: true);
      await db.userProfileDao.insertOrUpdateProfile(
        const ProfileModel(
          fullName: 'Aarav Patel',
          programme: 'B.Tech (CSE)',
          semester: '6',
          batch: 'B2',
          enrollmentNo: '24010109999',
          rollNo: '42',
        ),
      );

      final ctrl = Get.put(ReviewFeedbackController());
      ctrl.currentModule.value = PracticeModule.mockInterview;
      ctrl.sessionRoleOrTopic.value = 'Flutter Engineer Mock';
      ctrl.overallScore.value = 88;
      ctrl.overallGrade.value = 'Strong';
      ctrl.sessionDuration.value = const Duration(minutes: 5, seconds: 15);
      ctrl.metrics.assignAll(const [
        FeedbackMetric(
          title: 'Subject Knowledge',
          score: 18,
          maxScore: 20,
          icon: Icons.code_rounded,
          status: 'Excellent',
        ),
      ]);

      final resolvedProfile = await ctrl.resolveStudentProfile();
      expect(resolvedProfile.fullName, equals('Aarav Patel'));
      expect(resolvedProfile.enrollmentNo, equals('24010109999'));

      final downloadedPath = await ctrl.downloadPdfReport();
      expect(downloadedPath, isNotNull);
      final downloadedFile = File(downloadedPath!);
      expect(downloadedFile.existsSync(), isTrue);
      expect(downloadedFile.lengthSync(), greaterThan(500));
      addTearDown(() {
        if (downloadedFile.existsSync()) downloadedFile.deleteSync();
      });

      final sharedPath = await ctrl.shareReport();
      expect(sharedPath, isNotNull);
      final sharedFile = File(sharedPath!);
      expect(sharedFile.existsSync(), isTrue);
      expect(sharedFile.lengthSync(), greaterThan(500));
      addTearDown(() {
        if (sharedFile.existsSync()) sharedFile.deleteSync();
      });
    });

    testWidgets('ReviewFeedbackView renders Download PDF and Share Report buttons cleanly', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      Get.put(HomeController());
      Get.put(ProfileController());
      Get.put(ReviewFeedbackController());

      await tester.pumpWidget(
        GetMaterialApp(
          theme: AppTheme.darkTheme,
          home: const ReviewFeedbackView(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Download PDF'), findsOneWidget);
      expect(find.text('Share Report'), findsOneWidget);
      expect(find.text('Back to Home'), findsOneWidget);
      expect(find.text('Remaining Session'), findsOneWidget);
    });
  });
}
