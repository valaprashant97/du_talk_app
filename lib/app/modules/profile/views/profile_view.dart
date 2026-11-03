import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../controllers/profile_controller.dart';
import '../widgets/profile_activity_heatmap.dart';
import '../widgets/profile_avatar_card.dart';
import '../widgets/profile_details_section.dart';
import '../widgets/profile_header.dart';

class ProfileView extends StatelessWidget {
  const ProfileView({super.key});

  ProfileController get controller => Get.isRegistered<ProfileController>()
      ? Get.find<ProfileController>()
      : Get.put(ProfileController());

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.loadSessionsFromDatabase();
    });

    final scrollController = ScrollController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dividerColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Scrollbar(
        controller: scrollController,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxl,
            vertical: AppSpacing.xl,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const ProfileHeader(),

                  AppSpacing.h24,
                  Divider(height: 1, thickness: 1, color: dividerColor),
                  AppSpacing.h24,

                  LayoutBuilder(
                    builder: (context, constraints) {
                      // Two-column layout on desktop/tablet, single-column on mobile (< 768px)
                      final isMobile = constraints.maxWidth < 768;

                      if (isMobile) {
                        return const Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            ProfileAvatarCard(),
                            AppSpacing.h24,
                            ProfileDetailsSection(),
                          ],
                        );
                      }

                      return const Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left side: Profile avatar inside clean profile card with solid-color header
                          SizedBox(
                            width: 320,
                            child: ProfileAvatarCard(),
                          ),
                          AppSpacing.w24,
                          // Right side: Display all profile information in clean cards/rows
                          Expanded(
                            child: ProfileDetailsSection(),
                          ),
                        ],
                      );
                    },
                  ),

                  AppSpacing.h24,

                  // Daily Activity / Contribution Heatmap Section
                  const ProfileActivityHeatmap(),

                  AppSpacing.h32,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
