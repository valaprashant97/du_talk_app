import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../routes/app_routes.dart';
import '../../../services/ai_service.dart';
import '../../../services/whisper_stt_service.dart';
import '../../home/controllers/home_controller.dart';
import '../widgets/ai_connection_error_dialog.dart';
import '../../profile/controllers/profile_controller.dart';
import '../../../data/models/profile_model.dart';

class SessionController extends GetxController {
  static SessionController get to => Get.find<SessionController>();
  final Rx<PracticeModule> selectedModule = PracticeModule.mockInterview.obs;

  // --- MOCK INTERVIEW OPTIONS ---
  static const List<String> educationOptions = [
    'B.Tech (CSE)',
    'B.Tech (AI & ML)',
    'B.Tech (Civil)',
    'B.Tech (ECE)',
    'BCA',
    'MCA',
    'B.Sc. (IT)',
    'MBA',
    'Diploma',
    'Ph.D',
  ];

  static const List<String> targetJobRoles = [
    'Software Engineer',
    'Flutter Developer',
    'Full Stack Developer',
    'Frontend Developer',
    'Backend Developer',
    'Data Analyst',
    'AI/ML Engineer',
    'DevOps Engineer',
    'UI/UX Designer',
    'HR Executive',
  ];

  static const List<String> softSkillsOptions = [
    'Communication',
    'Problem Solving',
    'Technical Knowledge',
    'Teamwork',
    'Adaptability',
    'Leadership',
    'Time Management',
    'Critical Thinking',
  ];

  static const List<String> technicalSkillsOptions = [
    'Flutter',
    'Dart',
    'Python',
    'Java',
    'C++',
    'JavaScript',
    'TypeScript',
    'React',
    'Node.js',
    'SQL',
    'MongoDB',
    'Docker',
    'AWS',
    'AI & Machine Learning',
    'Git & GitHub',
  ];

  final RxString selectedEducation = 'B.Tech (CSE)'.obs;
  final Rx<InterviewType> selectedInterviewType = InterviewType.technical.obs;
  final RxString targetJobRole = 'Software Engineer'.obs;
  TextEditingController targetCompanyController = TextEditingController();
  final RxSet<String> selectedSoftSkills = <String>{
    'Communication',
    'Problem Solving',
  }.obs;
  final RxSet<String> selectedTechnicalSkills = <String>{
    'Flutter',
    'Dart',
  }.obs;
  final Rx<DifficultyLevel> mockDifficulty = DifficultyLevel.intermediate.obs;

  // --- ENGLISH CONVERSATION OPTIONS ---
  static const List<String> conversationTopics = [
    'Daily Life',
    'College Life',
    'Travel',
    'Technology',
    'Job & Career',
    'Interview',
    'Business',
    'Random Conversation',
    'Custom Topic',
  ];

  final RxString selectedTopic = 'Daily Life'.obs;
  TextEditingController customTopicController = TextEditingController();
  final Rx<AiPersonality> selectedPersonality = AiPersonality.friendly.obs;
  final Rx<LanguageDialect> selectedDialect = LanguageDialect.english.obs;
  final Rx<CorrectionMode> selectedCorrectionMode =
      CorrectionMode.importantMistakes.obs;
  final Rx<ConversationStyle> selectedConversationStyle =
      ConversationStyle.normal.obs;
  final Rx<AiResponseStyle> selectedResponseStyle =
      AiResponseStyle.natural.obs;
  final Rx<DifficultyLevel> englishDifficulty = DifficultyLevel.intermediate.obs;

  final RxBool isStarting = false.obs;

  @override
  void onInit() {
    super.onInit();
    targetCompanyController = TextEditingController();
    customTopicController = TextEditingController();
    _syncEducationFromProfile();
  }

  void _syncEducationFromProfile() {
    if (Get.isRegistered<ProfileController>()) {
      syncWithProfile(ProfileController.to.profile.value);
      ever(ProfileController.to.profile, (ProfileModel updated) {
        syncWithProfile(updated);
      });
    }
  }

  void syncWithProfile(ProfileModel p) {
    final prog = p.programme.trim();
    if (prog.isNotEmpty && prog != 'Not Specified' && prog != '-') {
      selectedEducation.value = prog;
    }
  }

  void selectModule(PracticeModule module) {
    if (selectedModule.value != module) {
      selectedModule.value = module;
    }
  }

  void setEducation(String education) {
    selectedEducation.value = education;
  }

  void setInterviewType(InterviewType type) {
    selectedInterviewType.value = type;
  }

  void setTargetJobRole(String role) {
    targetJobRole.value = role;
  }

  void toggleSoftSkill(String skill) {
    if (selectedSoftSkills.contains(skill)) {
      if (selectedSoftSkills.length > 1) {
        selectedSoftSkills.remove(skill);
      }
    } else {
      selectedSoftSkills.add(skill);
    }
  }

  void toggleTechnicalSkill(String skill) {
    if (selectedTechnicalSkills.contains(skill)) {
      if (selectedTechnicalSkills.length > 1) {
        selectedTechnicalSkills.remove(skill);
      }
    } else {
      selectedTechnicalSkills.add(skill);
    }
  }

  void setMockDifficulty(DifficultyLevel level) {
    mockDifficulty.value = level;
  }

  void setTopic(String topic) {
    selectedTopic.value = topic;
  }

  void setPersonality(AiPersonality personality) {
    selectedPersonality.value = personality;
  }

  void setDialect(LanguageDialect dialect) {
    selectedDialect.value = dialect;
  }

  void setCorrectionMode(CorrectionMode mode) {
    selectedCorrectionMode.value = mode;
  }

  void setConversationStyle(ConversationStyle style) {
    selectedConversationStyle.value = style;
  }

  void setResponseStyle(AiResponseStyle style) {
    selectedResponseStyle.value = style;
  }

  void setEnglishDifficulty(DifficultyLevel level) {
    englishDifficulty.value = level;
  }

  bool get isCustomTopic => selectedTopic.value == 'Custom Topic';

  String get summaryText {
    if (selectedModule.value == PracticeModule.mockInterview) {
      final company = targetCompanyController.text.trim();
      final companyStr = company.isNotEmpty ? ' • $company' : '';
      return '${selectedInterviewType.value.label} • ${targetJobRole.value}$companyStr • ${mockDifficulty.value.label}';
    } else {
      final topic = isCustomTopic
          ? (customTopicController.text.trim().isNotEmpty
              ? customTopicController.text.trim()
              : 'Custom Topic')
          : selectedTopic.value;
      return '$topic • ${selectedPersonality.value.label} • ${englishDifficulty.value.label}';
    }
  }

  String get selectedModulesMarqueeText {
    final items = <String>[];
    if (selectedModule.value == PracticeModule.mockInterview) {
      items.add(selectedModule.value.title);
      if (targetJobRole.value.isNotEmpty) items.add(targetJobRole.value);
      items.add(selectedInterviewType.value.label);
      if (selectedEducation.value.isNotEmpty) items.add(selectedEducation.value);
      if (selectedTechnicalSkills.isNotEmpty) {
        items.add(selectedTechnicalSkills.join(', '));
      }
      if (selectedSoftSkills.isNotEmpty) {
        items.add(selectedSoftSkills.join(', '));
      }
      final company = targetCompanyController.text.trim();
      if (company.isNotEmpty) items.add(company);
      items.add(mockDifficulty.value.label);
    } else {
      items.add(selectedModule.value.title);
      final topic = isCustomTopic
          ? (customTopicController.text.trim().isNotEmpty
              ? customTopicController.text.trim()
              : 'Custom Topic')
          : selectedTopic.value;
      items.add(topic);
      items.add(selectedPersonality.value.label);
      items.add(selectedDialect.value.label);
      items.add(selectedCorrectionMode.value.label);
      items.add(selectedConversationStyle.value.label);
      items.add(selectedResponseStyle.value.label);
      items.add(englishDifficulty.value.label);
    }
    return items.join(' • ');
  }

  Timer? _startTimer;

  bool validateConfiguration() {
    if (selectedModule.value == PracticeModule.mockInterview) {
      if (targetJobRole.value.trim().isEmpty) {
        AppSnackbar.show(
          'Please select a target job role for the mock interview.',
        );
        return false;
      }
      if (selectedTechnicalSkills.isEmpty && selectedSoftSkills.isEmpty) {
        AppSnackbar.show(
          'Please select at least one technical or evaluation skill.',
        );
        return false;
      }
    } else {
      if (isCustomTopic && customTopicController.text.trim().isEmpty) {
        AppSnackbar.show(
          'Please enter a topic for your English conversation practice.',
        );
        return false;
      }
    }
    return true;
  }

  Future<void> startPractice() async {
    if (!validateConfiguration()) return;

    isStarting.value = true;

    try {
      final aiService = Get.isRegistered<AiService>() ? AiService.to : null;
      if (aiService != null) {
        final verification = await aiService.verifyActiveProviderAndModel();
        if (!verification.isAvailable) {
          isStarting.value = false;
          _showAiUnavailableDialog(verification);
          return;
        }
      }

      final sttService = Get.isRegistered<WhisperSttService>()
          ? WhisperSttService.to
          : null;
      final isWhisperReady = sttService != null &&
          !sttService.isDownloadingModel.value &&
          await sttService.checkModelStatus();
      if (!isWhisperReady) {
        isStarting.value = false;
        _showVoiceModelUnavailableDialog(sttService?.selectedModel.value);
        return;
      }

      _startTimer?.cancel();
      _startTimer = Timer(const Duration(milliseconds: 300), () {
        isStarting.value = false;
        Get.toNamed(
          AppRoutes.interviewSession,
          arguments: {
            'isNewSession': true,
            'module': selectedModule.value,
          },
        );
      });
    } catch (e) {
      isStarting.value = false;
      _showAiUnavailableDialog(
        AiVerificationResult.failure(
          providerName: 'AI Provider',
          errorMessage: e.toString(),
          suggestion: 'Please verify your AI configuration in Settings.',
        ),
      );
    }
  }

  void _showVoiceModelUnavailableDialog(WhisperSttModel? model) {
    final context = Get.context;
    if (context == null) return;
    showAiConnectionErrorDialog(
      context: context,
      providerName: 'Voice Recognition',
      errorMessage: 'Voice recognition model is not downloaded.',
      suggestion: 'Please download the model from Settings first.',
      iconOverride: Icons.mic_off_rounded,
      onOpenSettings: () {
        if (Get.isRegistered<HomeController>()) {
          HomeController.to.changeTab(SidebarTab.settings);
        } else {
          Get.toNamed(AppRoutes.settings);
        }
      },
    );
  }

  void _showAiUnavailableDialog(AiVerificationResult result) {
    final context = Get.context;
    if (context != null) {
      showAiConnectionErrorDialog(
        context: context,
        providerName: result.providerName,
        errorMessage: result.errorMessage ?? 'Unable to connect to AI provider.',
        suggestion: result.suggestion,
        failureReason: result.failureReason,
        onOpenSettings: () {
          if (Get.isRegistered<HomeController>()) {
            HomeController.to.changeTab(SidebarTab.settings);
          }
        },
      );
    }
  }

  @override
  void onClose() {
    _startTimer?.cancel();
    targetCompanyController.dispose();
    customTopicController.dispose();
    super.onClose();
  }
}
