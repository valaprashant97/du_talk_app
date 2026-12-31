import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/session_controller.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../data/enums/practice_enums.dart';
import '../widgets/english_conversation_form.dart';
import '../widgets/mock_interview_form.dart';
import '../widgets/session_header.dart';

class SessionView extends StatefulWidget {
  const SessionView({super.key});

  @override
  State<SessionView> createState() => _SessionViewState();
}

class _SessionViewState extends State<SessionView> {
  final ScrollController _scrollController = ScrollController();

  SessionController get controller => Get.isRegistered<SessionController>()
      ? Get.find<SessionController>()
      : Get.put(SessionController());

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
                      Obx(() {
                        return SessionHeader(
                          selectedModule: controller.selectedModule.value,
                          onSelectModule: controller.selectModule,
                        );
                      }),
                      AppSpacing.h24,
                      Divider(height: 1, thickness: 1, color: dividerColor),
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
          );
        },
      ),
    );
  }
}
