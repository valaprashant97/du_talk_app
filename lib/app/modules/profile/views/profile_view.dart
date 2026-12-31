import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../controllers/profile_controller.dart';
import '../widgets/profile_activity_heatmap.dart';
import '../widgets/profile_avatar_card.dart';
import '../widgets/profile_details_section.dart';
import '../widgets/profile_header.dart';

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final ScrollController _scrollController = ScrollController();

  ProfileController get controller => Get.isRegistered<ProfileController>()
      ? Get.find<ProfileController>()
      : Get.put(ProfileController());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      controller.loadSessionsFromDatabase();
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dividerColor = AppColors.border(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxWidth < AppSpacing.compactBreakpoint;
          final padding = isCompact
              ? AppSpacing.pagePaddingCompact
              : AppSpacing.pagePaddingDesktop;

          return Scrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            child: SingleChildScrollView(
              controller: _scrollController,
              padding: EdgeInsets.all(padding),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSpacing.contentMaxWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const ProfileHeader(),
                      AppSpacing.h24,
                      Divider(height: 1, thickness: 1, color: dividerColor),
                      AppSpacing.h24,
                      LayoutBuilder(
                        builder: (context, inner) {
                          final isMobile = inner.maxWidth < 768;

                          if (isMobile) {
                            return const Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                ProfileAvatarCard(isExpanded: false),
                                AppSpacing.h24,
                                ProfileDetailsSection(),
                              ],
                            );
                          }

                          return const IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                SizedBox(
                                  width: 320,
                                  child: ProfileAvatarCard(isExpanded: true),
                                ),
                                AppSpacing.w24,
                                Expanded(
                                  child: ProfileDetailsSection(),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                      AppSpacing.h24,
                      const ProfileActivityHeatmap(),
                      AppSpacing.h32,
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
