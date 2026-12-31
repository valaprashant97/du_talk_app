import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_spacing.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../profile/views/profile_view.dart';
import '../../profile/widgets/first_time_profile_setup_dialog.dart';
import '../../progress/views/progress_view.dart';
import '../../session/views/session_view.dart';
import '../../settings/views/settings_view.dart';
import '../widgets/desktop_sidebar.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({super.key});

  Widget _buildContent(SidebarTab selectedTab) {
    switch (selectedTab) {
      case SidebarTab.sessions:
        return const SessionView();
      case SidebarTab.progress:
        return const ProgressView();
      case SidebarTab.profile:
        return const ProfileView();
      case SidebarTab.settings:
        return const SettingsView();
    }
  }

  Widget _buildMainShell() {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < AppSpacing.compactBreakpoint) {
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

                return AnimatedSwitcher(
                  duration: AppDurations.resolve(context, AppDurations.page),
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
              }),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!Get.isRegistered<ProfileController>()) {
      return Scaffold(body: _buildMainShell());
    }

    final profileCtrl = Get.find<ProfileController>();
    return Scaffold(
      body: Obx(() {
        if (!profileCtrl.isProfileCheckComplete.value) {
          return const Center(child: CircularProgressIndicator());
        }
        if (profileCtrl.requiresInitialSetup.value) {
          return Stack(
            fit: StackFit.expand,
            children: [
              IgnorePointer(
                child: ExcludeFocus(
                  child: _buildMainShell(),
                ),
              ),
              const FirstTimeProfileSetupDialog(isOnboarding: true),
            ],
          );
        }
        return _buildMainShell();
      }),
    );
  }
}
