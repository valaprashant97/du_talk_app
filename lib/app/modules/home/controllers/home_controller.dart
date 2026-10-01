import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../data/models/chat_session_item.dart';
import '../../../routes/app_routes.dart';

class HomeController extends GetxController {
  static HomeController get to => Get.find<HomeController>();

  final Rx<SidebarTab> selectedTab = SidebarTab.sessions.obs;
  final RxBool isCollapsed = false.obs;

  final List<SidebarTab> mainTabs = const [
    SidebarTab.sessions,
    SidebarTab.progress,
    SidebarTab.profile,
  ];

  final SidebarTab settingsTab = SidebarTab.settings;

  // --- RECENT CHATS / SESSIONS STATE ---
  final RxList<ChatSessionItem> recentChats = <ChatSessionItem>[
    ChatSessionItem(
      id: 'chat_1',
      title: 'Software Engineer Mock',
      module: PracticeModule.mockInterview,
      updatedAt: DateTime.now().subtract(const Duration(minutes: 15)),
      startTime: DateTime.now().subtract(const Duration(minutes: 32)),
      endTime: DateTime.now().subtract(const Duration(minutes: 15)),
    ),
    ChatSessionItem(
      id: 'chat_2',
      title: 'Daily Fluency & Idioms',
      module: PracticeModule.englishConversation,
      updatedAt: DateTime.now().subtract(const Duration(hours: 2)),
      startTime: DateTime.now().subtract(const Duration(hours: 2, minutes: 20)),
      endTime: DateTime.now().subtract(const Duration(hours: 2)),
    ),
    ChatSessionItem(
      id: 'chat_3',
      title: 'HR Behavioral Round',
      module: PracticeModule.mockInterview,
      updatedAt: DateTime.now().subtract(const Duration(days: 1)),
      startTime: DateTime.now().subtract(const Duration(days: 1, minutes: 45)),
      endTime: DateTime.now().subtract(const Duration(days: 1)),
    ),
    ChatSessionItem(
      id: 'chat_4',
      title: 'Casual Conversation',
      module: PracticeModule.englishConversation,
      updatedAt: DateTime.now().subtract(const Duration(days: 2)),
      startTime: DateTime.now().subtract(const Duration(days: 2, minutes: 15)),
      endTime: DateTime.now().subtract(const Duration(days: 2)),
    ),
    ChatSessionItem(
      id: 'chat_5',
      title: 'Full-Stack System Design',
      module: PracticeModule.mockInterview,
      updatedAt: DateTime.now().subtract(const Duration(days: 4)),
      startTime: DateTime.now().subtract(const Duration(days: 4, minutes: 50)),
      endTime: DateTime.now().subtract(const Duration(days: 4)),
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
