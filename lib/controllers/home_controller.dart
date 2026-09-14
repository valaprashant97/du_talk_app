import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/app_constants.dart';

class HomeController extends GetxController {
  final Rx<SidebarTab> selectedTab = SidebarTab.sessions.obs;
  final RxBool isCollapsed = false.obs;

  final List<SidebarTab> mainTabs = const [
    SidebarTab.sessions,
    SidebarTab.progress,
    SidebarTab.achievements,
    SidebarTab.profile,
  ];

  final SidebarTab settingsTab = SidebarTab.settings;

  void changeTab(SidebarTab tab) {
    if (selectedTab.value != tab) {
      selectedTab.value = tab;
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
