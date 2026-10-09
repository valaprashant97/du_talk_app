import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/models/chat_session_item.dart';
import '../../../routes/app_routes.dart';
import '../../../services/tts_service.dart';

class HomeController extends GetxController {
  static HomeController get to => Get.find<HomeController>();

  final Rx<SidebarTab> selectedTab = SidebarTab.sessions.obs;
  final RxBool isCollapsed = false.obs;

  final List<SidebarTab> mainTabs = const [
    SidebarTab.sessions,
    SidebarTab.progress,
    SidebarTab.profile,
    SidebarTab.settings,
  ];

  final SidebarTab settingsTab = SidebarTab.settings;

  // --- RECENT CHATS / SESSIONS STATE ---
  final RxList<ChatSessionItem> recentChats = <ChatSessionItem>[
    ChatSessionItem(
      id: 'chat_1',
      title: 'Flutter Developer Interview',
      module: PracticeModule.mockInterview,
      updatedAt: DateTime.now().subtract(const Duration(minutes: 15)),
      startTime: DateTime.now().subtract(const Duration(minutes: 32)),
      endTime: DateTime.now().subtract(const Duration(minutes: 15)),
      score: 79,
      messageCount: 18,
      summary:
          'Demonstrated good technical knowledge in Flutter and state management with clear, relevant responses.',
      strengths: const [
        'Good technical knowledge',
        'Relevant answers',
        'Clear problem-solving approach',
      ],
      areasToImprove: const [
        'Improve answer structure with STAR method',
        'Give more concise responses on edge cases',
      ],
    ),
    ChatSessionItem(
      id: 'chat_2',
      title: 'Daily Life Conversation',
      module: PracticeModule.englishConversation,
      updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
      startTime: DateTime.now().subtract(const Duration(hours: 2, minutes: 20)),
      endTime: DateTime.now().subtract(const Duration(hours: 2)),
      score: 86,
      messageCount: 20,
      summary:
          'Spoke with great confidence, natural conversational pacing, and strong comprehension on daily topics.',
      strengths: const [
        'Good speaking confidence',
        'Clear sentence formation',
        'Natural conversational rhythm',
      ],
      areasToImprove: const [
        'Reduce filler words',
        'Improve vocabulary variety',
      ],
    ),
    ChatSessionItem(
      id: 'chat_3',
      title: 'HR Behavioral Round',
      module: PracticeModule.mockInterview,
      updatedAt: DateTime.now().subtract(const Duration(days: 1)),
      startTime: DateTime.now().subtract(const Duration(days: 1, minutes: 45)),
      endTime: DateTime.now().subtract(const Duration(days: 1)),
      score: 83,
      messageCount: 14,
      summary:
          'Polite and professional delivery with solid situational reasoning. Clear articulation of career goals.',
      strengths: const [
        'Professional composure and polite demeanor',
        'Strong alignment with team collaboration values',
      ],
      areasToImprove: const [
        'Highlight quantifiable achievements from past projects',
        'Structure responses with succinct conclusions',
      ],
    ),
    ChatSessionItem(
      id: 'chat_4',
      title: 'Casual Conversation & Idioms',
      module: PracticeModule.englishConversation,
      updatedAt: DateTime.now().subtract(const Duration(days: 2)),
      startTime: DateTime.now().subtract(const Duration(days: 2, minutes: 15)),
      endTime: DateTime.now().subtract(const Duration(days: 2)),
      score: 88,
      messageCount: 16,
      summary:
          'Excellent spontaneous conversational flow with accurate idioms and active listening comprehension.',
      strengths: const [
        'Expressive conversational tone and rich vocabulary',
        'High listening comprehension and natural inflection',
      ],
      areasToImprove: const [
        'Watch subtle subject-verb agreement in fast speech',
      ],
    ),
    ChatSessionItem(
      id: 'chat_5',
      title: 'Full-Stack System Design Mock',
      module: PracticeModule.mockInterview,
      updatedAt: DateTime.now().subtract(const Duration(days: 4)),
      startTime: DateTime.now().subtract(const Duration(days: 4, minutes: 50)),
      endTime: DateTime.now().subtract(const Duration(days: 4)),
      score: 77,
      messageCount: 22,
      summary:
          'Good high-level architectural insight with structured breakdown of system components and caching layers.',
      strengths: const [
        'Logical system decomposition and data modeling',
        'Confident articulation of trade-offs',
      ],
      areasToImprove: const [
        'Detail microservice failover and telemetry metrics',
        'Manage time allocation across high-level vs deep-dive',
      ],
    ),
  ].obs;

  final RxnString activeChatId = RxnString();

  void selectChat(String id) {
    activeChatId.value = id;
    if (selectedTab.value != SidebarTab.sessions) {
      selectedTab.value = SidebarTab.sessions;
    }
  }

  void startNewSession() {
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
    activeChatId.value = null;
    if (selectedTab.value != SidebarTab.sessions) {
      selectedTab.value = SidebarTab.sessions;
    }
    if (Get.currentRoute == AppRoutes.interviewSession ||
        Get.currentRoute == AppRoutes.reviewFeedback) {
      Get.until((route) => route.settings.name == AppRoutes.home);
    }
  }

  void deleteChat(String id) {
    recentChats.removeWhere((chat) => chat.id == id);
    if (activeChatId.value == id) {
      activeChatId.value = null;
    }
  }

  void renameChat(String id, String newTitle) {
    final index = recentChats.indexWhere((chat) => chat.id == id);
    if (index != -1) {
      recentChats[index] = recentChats[index].copyWith(
        title: newTitle.trim(),
        updatedAt: DateTime.now(),
      );
    }
  }

  void addChatSession(ChatSessionItem session) {
    recentChats.insert(0, session);
    activeChatId.value = session.id;
  }

  void changeTab(SidebarTab tab) {
    if (Get.isRegistered<TtsService>()) {
      TtsService.to.stop();
    }
    if (selectedTab.value != tab) {
      selectedTab.value = tab;
      if (tab != SidebarTab.sessions) {
        activeChatId.value = null;
      }
    }
    if (Get.currentRoute == AppRoutes.interviewSession ||
        Get.currentRoute == AppRoutes.reviewFeedback) {
      Get.until((route) => route.settings.name == AppRoutes.home);
    }
  }

  void toggleSidebar() {
    isCollapsed.value = !isCollapsed.value;
  }

  void setCollapsed(bool collapsed) {
    if (isCollapsed.value != collapsed) {
      isCollapsed.value = collapsed;
    }
  }

  void toggleTheme(BuildContext context) {
    final isCurrentDark = Theme.of(context).brightness == Brightness.dark;
    Get.changeThemeMode(
      isCurrentDark ? ThemeMode.light : ThemeMode.dark,
    );
  }
}
