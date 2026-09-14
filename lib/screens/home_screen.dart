import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../core/app_constants.dart';
import 'achievements.dart';
import 'profile.dart';
import 'progress.dart';
import 'session.dart';
import 'settings.dart';
import 'widgets/desktop_header.dart';
import 'widgets/desktop_sidebar.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  Widget _buildContent(SidebarTab selectedTab) {
    switch (selectedTab) {
      case SidebarTab.sessions:
        return const SessionScreen();
      case SidebarTab.progress:
        return const ProgressScreen();
      case SidebarTab.achievements:
        return const AchievementsScreen();
      case SidebarTab.profile:
        return const ProfileScreen();
      case SidebarTab.settings:
        return const SettingsScreen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = Get.isRegistered<HomeController>()
        ? Get.find<HomeController>()
        : Get.put(HomeController());

    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth < AppConstants.minDesktopWidth) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              controller.setCollapsed(true);
            });
          }

          return Row(
            children: [
              const DesktopSidebar(),
              Expanded(
                child: Obx(() {
                  final currentTab = controller.selectedTab.value;
                  final showHeader = currentTab == SidebarTab.settings;

                  final content = AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    transitionBuilder: (child, animation) {
                      return FadeTransition(
                        opacity: animation,
                        child: child,
                      );
                    },
                    child: KeyedSubtree(
                      key: ValueKey(currentTab),
                      child: _buildContent(currentTab),
                    ),
                  );

                  if (showHeader) {
                    return Column(
                      children: [
                        const DesktopHeader(),
                        Expanded(child: content),
                      ],
                    );
                  }

                  return content;
                }),
              ),
            ],
          );
        },
      ),
    );
  }
}
