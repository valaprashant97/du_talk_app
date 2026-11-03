import 'package:du_talk_app/app/core/theme/app_theme.dart';
import 'package:du_talk_app/app/data/database/app_database.dart';
import 'package:du_talk_app/app/data/enums/practice_enums.dart';
import 'package:du_talk_app/app/data/models/chat_session_item.dart';
import 'package:du_talk_app/app/modules/home/controllers/home_controller.dart';
import 'package:du_talk_app/app/modules/profile/controllers/profile_controller.dart';
import 'package:du_talk_app/app/modules/profile/widgets/profile_activity_heatmap.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

void main() {
  late AppDatabase db;

  setUp(() async {
    Get.reset();
    AppDatabase.initializeFfiIfNeeded();
    db = await AppDatabase.instance.init(inMemory: true);
    await db.clearAllData();
  });

  tearDown(() async {
    Get.reset();
    await db.close();
  });

  group('Profile Daily Activity Heatmap & SQLite Integration Tests', () {
    test('Connects to SQLite database and aggregates daily English and Mock Interview sessions',
        () async {
      final now = DateTime.now();
      final todayUtc = DateTime.utc(now.year, now.month, now.day);

      // Insert real practice sessions into SQLite
      final session1 = ChatSessionItem(
        id: 'real_session_1',
        title: 'Senior Software Engineer Mock',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(minutes: 30)),
        score: 90,
        messageCount: 15,
      );

      final session2 = ChatSessionItem(
        id: 'real_session_2',
        title: 'Daily Life Small Talk',
        module: PracticeModule.englishConversation,
        updatedAt: now.subtract(const Duration(hours: 2)),
        score: 85,
        messageCount: 12,
      );

      final session3 = ChatSessionItem(
        id: 'real_session_3',
        title: 'System Design Mock',
        module: PracticeModule.mockInterview,
        updatedAt: now.subtract(const Duration(hours: 4)),
        score: 92,
        messageCount: 18,
      );

      // Insert into SQLite
      await db.chatSessionDao.insertSession(session1);
      await db.chatSessionDao.insertSession(session2);
      await db.chatSessionDao.insertSession(session3);

      final profileCtrl = ProfileController();
      Get.put<ProfileController>(profileCtrl);

      await profileCtrl.loadSessionsFromDatabase();

      // Total contributions should equal 3
      expect(profileCtrl.totalContributions, equals(3));
      expect(profileCtrl.activeDaysCount, equals(1));
      expect(profileCtrl.mockInterviewSessionsCount, equals(2));
      expect(profileCtrl.englishSessionsCount, equals(1));

      // Daily summary for today
      final summary = profileCtrl.getDailySummary(todayUtc);
      expect(summary.totalCount, equals(3));
      expect(summary.englishCount, equals(1));
      expect(summary.interviewCount, equals(2));
      expect(summary.sessions.length, equals(3));
      expect(summary.hasActivity, isTrue);
    });

    test('Excludes and purges static dummy placeholder sessions', () async {
      final now = DateTime.now();

      // Insert dummy sessions into SQLite
      await db.chatSessionDao.insertSession(ChatSessionItem(
        id: 'chat_1',
        title: 'Dummy 1',
        module: PracticeModule.mockInterview,
        updatedAt: now,
      ));
      await db.chatSessionDao.insertSession(ChatSessionItem(
        id: 'chat_2',
        title: 'Dummy 2',
        module: PracticeModule.englishConversation,
        updatedAt: now,
      ));

      // Insert 1 real user session
      await db.chatSessionDao.insertSession(ChatSessionItem(
        id: 'user_actual_session',
        title: 'My Real English Practice',
        module: PracticeModule.englishConversation,
        updatedAt: now,
      ));

      final profileCtrl = ProfileController();
      Get.put<ProfileController>(profileCtrl);
      await profileCtrl.loadSessionsFromDatabase();

      // Dummy sessions chat_1 and chat_2 must be filtered out
      expect(profileCtrl.totalContributions, equals(1));
      expect(profileCtrl.englishSessionsCount, equals(1));
      expect(profileCtrl.mockInterviewSessionsCount, equals(0));
    });

    test('Correctly handles days with no activity and future dates', () async {
      final now = DateTime.now();
      final profileCtrl = ProfileController();
      Get.put<ProfileController>(profileCtrl);
      await profileCtrl.loadSessionsFromDatabase();

      // Yesterday had no activity
      final yesterday = now.subtract(const Duration(days: 1));
      final yesterdaySummary = profileCtrl.getDailySummary(yesterday);
      expect(yesterdaySummary.totalCount, equals(0));
      expect(yesterdaySummary.hasActivity, isFalse);
      expect(yesterdaySummary.sessions, isEmpty);

      // Future date
      final futureDate = now.add(const Duration(days: 10));
      final futureSummary = profileCtrl.getDailySummary(futureDate);
      expect(futureSummary.totalCount, equals(0));
      expect(futureSummary.hasActivity, isFalse);
    });

    test('Updates heatmap dynamically when onSessionCompleted is called',
        () async {
      final now = DateTime.now();
      final profileCtrl = ProfileController();
      Get.put<ProfileController>(profileCtrl);
      await profileCtrl.loadSessionsFromDatabase();

      expect(profileCtrl.totalContributions, equals(0));

      final newSession = ChatSessionItem(
        id: 'session_dynamic_end',
        title: 'Dynamic Completed Interview',
        module: PracticeModule.mockInterview,
        updatedAt: now,
        score: 95,
      );

      // Simulate session end
      await db.chatSessionDao.insertSession(newSession);
      profileCtrl.onSessionCompleted(newSession);

      expect(profileCtrl.totalContributions, equals(1));
      expect(profileCtrl.mockInterviewSessionsCount, equals(1));
    });
  });
}
