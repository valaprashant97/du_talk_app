import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../controllers/home_controller.dart';
import '../controllers/session_controller.dart';
import '../core/app_colors.dart';
import '../core/app_spacing.dart';
import 'widgets/desktop_sidebar.dart';
import 'widgets/interview/interview_main_panel.dart';
import 'widgets/interview/interview_transcript_panel.dart';

/// Professional desktop Chat/Interview Session screen for DuTalk.
/// Features a clean desktop layout:
/// - Left: DesktopSidebar for persistent navigation, branding, and recent chats.
/// - Top: Chat Screen App Bar prominently displaying the selected module, role/topic,
///   difficulty, turn counter, and End Session button.
/// - Body: Clean two-column layout with the large main conversation panel on the left
///   and the compact Live Transcript panel on the right.
class InterviewSessionScreen extends StatefulWidget {
  const InterviewSessionScreen({super.key});

  @override
  State<InterviewSessionScreen> createState() => _InterviewSessionScreenState();
}

class _InterviewSessionScreenState extends State<InterviewSessionScreen> {
  bool _isListening = false;

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final bgColor =
        isDark ? AppColors.darkBackground : AppColors.lightBackground;

    // Ensure HomeController is initialized for DesktopSidebar
    if (!Get.isRegistered<HomeController>()) {
      Get.put(HomeController());
    }

    final sessionCtrl = Get.isRegistered<SessionController>()
        ? Get.find<SessionController>()
        : null;

    return Scaffold(
      backgroundColor: bgColor,
      body: Row(
        children: [
          // Left: Desktop Sidebar
          const DesktopSidebar(),

          // Main Content Area: Two-Column Interview Session Layout
          Expanded(
            child: LayoutBuilder(
                    builder: (context, constraints) {
                      final isCompact = constraints.maxWidth < 860;

                      final isEnglish = sessionCtrl?.selectedModule.value ==
                          PracticeModule.englishConversation;

                      final marqueeText = sessionCtrl != null
                          ? sessionCtrl.selectedModulesMarqueeText
                          : 'Mock Interview • Software Engineer • Technical • Intermediate • Flutter, Dart';

                      final questionText = isEnglish
                          ? 'Could you describe a challenging situation you faced recently, how you resolved it, and what you learned from the experience?'
                          : 'Could you explain the architectural difference between Flutter\'s StatelessWidget and StatefulWidget, and how the Element tree manages their lifecycle during state changes?';

                      final interviewerRole =
                          isEnglish ? 'Fluency Coach' : 'Technical Interviewer';

                      if (isCompact) {
                        // Fallback for smaller/narrow windows: vertical stack
                        return SingleChildScrollView(
                          padding: const EdgeInsets.all(AppSpacing.lg),
                          child: Column(
                            children: [
                              InterviewMainPanel(
                                selectedModulesText: marqueeText,
                                questionText: questionText,
                                interviewerRole: interviewerRole,
                                questionNumber: 3,
                                totalQuestions: 8,
                                onMicToggle: (listening) {
                                  setState(() => _isListening = listening);
                                },
                              ),
                              AppSpacing.h16,
                                SizedBox(
                                  height: 480,
                                  child: InterviewTranscriptPanel(
                                    isListening: _isListening,
                                    onEndSession: () => Get.back(),
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        // Standard Desktop Layout: Clean Two-Column Split
                        return Padding(
                          padding: const EdgeInsets.all(AppSpacing.xl),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Left Column: Large Main Conversation Panel
                              Expanded(
                                flex: 6,
                                child: InterviewMainPanel(
                                  selectedModulesText: marqueeText,
                                  questionText: questionText,
                                  interviewerRole: interviewerRole,
                                  questionNumber: 3,
                                  totalQuestions: 8,
                                  onMicToggle: (listening) {
                                    setState(() => _isListening = listening);
                                  },
                                ),
                              ),

                              AppSpacing.w20,

                              // Right Column: Compact Live Transcript Panel
                              SizedBox(
                                width: constraints.maxWidth > 1200 ? 380 : 320,
                                child: InterviewTranscriptPanel(
                                  isListening: _isListening,
                                  onEndSession: () => Get.back(),
                                ),
                              ),
                            ],
                          ),
                        );
                    },
                  ),
                ),
              ],
            ),
          );
        }
      }
