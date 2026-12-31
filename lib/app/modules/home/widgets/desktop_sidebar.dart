import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/constants/app_durations.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';
import '../../../services/tts_service.dart';
import 'collapsed_bottom_expand_button.dart';
import 'collapsed_header_button.dart';
import 'sidebar_item_tile.dart';
import 'sidebar_toggle_icon.dart';
import 'theme_toggle_tile.dart';

class DesktopSidebar extends GetView<HomeController> {
  final void Function(SidebarTab tab)? onTabSelected;

  const DesktopSidebar({super.key, this.onTabSelected});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final sidebarBg = isDark ? AppColors.darkSidebar : AppColors.lightSidebar;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final toggleIconColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final hoverBgColor = isDark ? AppColors.darkHover : AppColors.lightHover;

    return Obx(() {
      final isCollapsed = controller.isCollapsed.value;
      final selectedTab = controller.selectedTab.value;
      final targetWidth = isCollapsed
          ? AppSpacing.sidebarCollapsedWidth
          : AppSpacing.sidebarExpandedWidth;

      return AnimatedContainer(
        duration: AppDurations.resolve(context, AppDurations.selection),
        curve: Curves.easeInOut,
        width: targetWidth,
        decoration: BoxDecoration(
          color: sidebarBg,
          border: Border(
            right: BorderSide(color: borderColor, width: 1),
          ),
        ),
        child: ClipRect(
          child: OverflowBox(
            minWidth: targetWidth,
            maxWidth: targetWidth,
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: targetWidth,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 68,
                    padding: EdgeInsets.symmetric(
                      horizontal: isCollapsed ? AppSpacing.sm : AppSpacing.lg,
                    ),
                    alignment: Alignment.center,
                    child: isCollapsed
                        ? CollapsedHeaderButton(
                            onTap: controller.toggleSidebar,
                            iconColor: toggleIconColor,
                            hoverColor: hoverBgColor,
                          )
                        : Row(
                            children: [
                              Image.asset(
                                'assets/app_logo/logo.png',
                                width: 32,
                                height: 32,
                                fit: BoxFit.contain,
                              ),
                              AppSpacing.w12,
                              Expanded(
                                child: Text(
                                  AppConstants.appName,
                                  style: AppTypography.brandTitle.copyWith(
                                    color: isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.lightTextPrimary,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  isDark
                                      ? Icons.light_mode_rounded
                                      : Icons.dark_mode_rounded,
                                  size: 19,
                                  color: isDark
                                      ? AppColors.warning
                                      : AppColors.lightTextSecondary,
                                ),
                                tooltip: isDark
                                    ? 'Switch to Light Mode'
                                    : 'Switch to Dark Mode',
                                onPressed: () => controller.toggleTheme(context),
                                style: IconButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                  ),
                                ),
                                splashRadius: 20,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: AppSpacing.iconButtonSize,
                                  minHeight: AppSpacing.iconButtonSize,
                                ),
                              ),
                              AppSpacing.w4,
                              IconButton(
                                icon: SidebarToggleIcon(
                                  size: 20,
                                  color: toggleIconColor,
                                ),
                                tooltip: 'Collapse sidebar',
                                onPressed: controller.toggleSidebar,
                                style: IconButton.styleFrom(
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                  ),
                                ),
                                splashRadius: 20,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: AppSpacing.iconButtonSize,
                                  minHeight: AppSpacing.iconButtonSize,
                                ),
                              ),
                            ],
                          ),
                  ),

                  AppSpacing.h8,

                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: controller.mainTabs.map((SidebarTab tab) {
                      final isTabSelected = selectedTab == tab &&
                          (tab != SidebarTab.sessions ||
                              controller.activeChatId.value == null);

                      return SidebarItemTile(
                        tab: tab,
                        isSelected: isTabSelected,
                        isCollapsed: isCollapsed,
                        onTap: () {
                          if (Get.isRegistered<TtsService>()) {
                            TtsService.to.stop();
                          }
                          if (onTabSelected != null) {
                            onTabSelected!(tab);
                          } else {
                            controller.changeTab(tab);
                          }
                        },
                      );
                    }).toList(),
                  ),

                  const Spacer(),

                  if (isCollapsed) ...[
                    ThemeToggleTile(
                      isCollapsed: true,
                      isDark: isDark,
                      onToggle: () => controller.toggleTheme(context),
                    ),
                    const SizedBox(height: 4),
                    CollapsedBottomExpandButton(
                      onTap: controller.toggleSidebar,
                      iconColor: toggleIconColor,
                      hoverColor: hoverBgColor,
                    ),
                  ],

                  const SizedBox(height: AppSpacing.md),
                ],
              ),
            ),
          ),
        ),
      );
    });
  }
}
