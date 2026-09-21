import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../controllers/home_controller.dart';
import '../../core/app_colors.dart';
import '../../core/app_constants.dart';
import '../../core/app_spacing.dart';
import '../../core/app_typography.dart';
import 'chat_history_section.dart';
import 'collapsed_header_button.dart';
import 'sidebar_item_tile.dart';
import 'sidebar_toggle_icon.dart';
import 'theme_toggle_tile.dart';

/// Professional responsive desktop sidebar layout for DuTalk.
class DesktopSidebar extends GetView<HomeController> {
  const DesktopSidebar({super.key});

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
        duration: const Duration(milliseconds: 220),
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
                  // --- HEADER: LOGO + BRANDING + THEME TOGGLE (EXPANDED) + COLLAPSE/EXPAND ICON ---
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
                              // Dark/Light Mode toggle in header when expanded
                              IconButton(
                                icon: Icon(
                                  isDark
                                      ? Icons.light_mode_rounded
                                      : Icons.dark_mode_rounded,
                                  size: 19,
                                  color: isDark
                                      ? AppColors.warning
                                      : AppColors.primary,
                                ),
                                tooltip: isDark
                                    ? 'Switch to Light Mode'
                                    : 'Switch to Dark Mode',
                                onPressed: () => controller.toggleTheme(context),
                                splashRadius: 20,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                              ),
                              AppSpacing.w4,
                              // Sidebar Collapse Button
                              IconButton(
                                icon: SidebarToggleIcon(
                                  size: 20,
                                  color: toggleIconColor,
                                ),
                                tooltip: 'Collapse sidebar',
                                onPressed: controller.toggleSidebar,
                                splashRadius: 20,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 32,
                                  minHeight: 32,
                                ),
                              ),
                            ],
                          ),
                  ),

                  Divider(height: 1, thickness: 1, color: borderColor),

                  AppSpacing.h8,

                  // --- MAIN NAVIGATION ITEMS ---
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: controller.mainTabs.map((tab) {
                      final isTabSelected = selectedTab == tab &&
                          (tab != SidebarTab.sessions ||
                              controller.activeChatId.value == null);

                      return SidebarItemTile(
                        tab: tab,
                        isSelected: isTabSelected,
                        isCollapsed: isCollapsed,
                        onTap: () => controller.changeTab(tab),
                      );
                    }).toList(),
                  ),

                  AppSpacing.h8,
                  Divider(height: 1, thickness: 1, color: borderColor),
                  AppSpacing.h8,

                  // --- ALL CHATS / RECENT CHATS HISTORY ---
                  Expanded(
                    child: ChatHistorySection(
                      isCollapsed: isCollapsed,
                    ),
                  ),

                  Divider(height: 1, thickness: 1, color: borderColor),

                  AppSpacing.h8,

                  // --- SETTINGS ITEM ---
                  SidebarItemTile(
                    tab: controller.settingsTab,
                    isSelected: selectedTab == controller.settingsTab,
                    isCollapsed: isCollapsed,
                    onTap: () => controller.changeTab(controller.settingsTab),
                  ),

                  // --- DARK & LIGHT MODE TOGGLE (at bottom only when collapsed) ---
                  if (isCollapsed)
                    ThemeToggleTile(
                      isCollapsed: true,
                      isDark: isDark,
                      onToggle: () => controller.toggleTheme(context),
                    ),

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
