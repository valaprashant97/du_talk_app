import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/session_controller.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/enums/practice_enums.dart';
import '../widgets/english_conversation_form.dart';
import '../widgets/mock_interview_form.dart';
import '../widgets/module_selector_card.dart';
import '../widgets/session_header.dart';

class SessionView extends StatelessWidget {
  const SessionView({super.key});

  SessionController get controller => Get.isRegistered<SessionController>()
      ? Get.find<SessionController>()
      : Get.put(SessionController());

  @override
  Widget build(BuildContext context) {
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
                  const SessionHeader(),

                  AppSpacing.h24,
                  Divider(height: 1, thickness: 1, color: dividerColor),
                  AppSpacing.h24,

                  Obx(() {
                    final currentModule = controller.selectedModule.value;

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final isNarrow = constraints.maxWidth < 680;

                        final cardMock = ModuleSelectorCard(
                          module: PracticeModule.mockInterview,
                          isSelected:
                              currentModule == PracticeModule.mockInterview,
                          onTap: () => controller
                              .selectModule(PracticeModule.mockInterview),
                        );

                        final cardEnglish = ModuleSelectorCard(
                          module: PracticeModule.englishConversation,
                          isSelected:
                              currentModule == PracticeModule.englishConversation,
                          onTap: () => controller
                              .selectModule(PracticeModule.englishConversation),
                        );

                        if (isNarrow) {
                          return Column(
                            children: [
                              cardMock,
                              AppSpacing.h16,
                              cardEnglish,
                            ],
                          );
                        }

                        return IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(child: cardMock),
                              AppSpacing.w20,
                              Expanded(child: cardEnglish),
                            ],
                          ),
                        );
                      },
                    );
                  }),

                  AppSpacing.h24,

                  Obx(() {
                    final currentModule = controller.selectedModule.value;

                    if (currentModule == PracticeModule.mockInterview) {
                      return const MockInterviewForm(
                        key: ValueKey('mock_interview_form'),
                      );
                    } else {
                      return const EnglishConversationForm(
                        key: ValueKey('english_conversation_form'),
                      );
                    }
                  }),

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
