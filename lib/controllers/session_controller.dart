import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../core/app_colors.dart';

enum PracticeModule {
  mockInterview,
  englishConversation;

  String get title {
    switch (this) {
      case PracticeModule.mockInterview:
        return 'Mock Interview';
      case PracticeModule.englishConversation:
        return 'English Conversation';
    }
  }

  String get description {
    switch (this) {
      case PracticeModule.mockInterview:
        return 'Technical, HR, and domain-specific interview practice with AI feedback.';
      case PracticeModule.englishConversation:
        return 'Real-time interactive spoken English practice, fluency & grammar correction.';
    }
  }

  IconData get icon {
    switch (this) {
      case PracticeModule.mockInterview:
        return Icons.business_center_rounded;
      case PracticeModule.englishConversation:
        return Icons.translate;
    }
  }
}

enum DifficultyLevel {
  beginner,
  intermediate,
  advanced;

  String get label {
    switch (this) {
      case DifficultyLevel.beginner:
        return 'Beginner';
      case DifficultyLevel.intermediate:
        return 'Intermediate';
      case DifficultyLevel.advanced:
        return 'Advanced';
    }
  }
}

enum InterviewType {
  technical,
  nonTechnical,
  hr,
  internshipPlacement;

  String get label {
    switch (this) {
      case InterviewType.technical:
        return 'Technical';
      case InterviewType.nonTechnical:
        return 'Non Technical';
      case InterviewType.hr:
        return 'HR';
      case InterviewType.internshipPlacement:
        return 'Internship / Placement';
    }
  }
}

enum AiPersonality {
  friendly,
  professional,
  teacher,
  casual,
  motivational;

  String get label {
    switch (this) {
      case AiPersonality.friendly:
        return 'Friendly';
      case AiPersonality.professional:
        return 'Professional';
      case AiPersonality.teacher:
        return 'Teacher';
      case AiPersonality.casual:
        return 'Casual';
      case AiPersonality.motivational:
        return 'Motivational';
    }
  }
}

enum LanguageDialect {
  english,
  hinglish,
  gujaratiEnglish;

  String get label {
    switch (this) {
      case LanguageDialect.english:
        return 'English';
      case LanguageDialect.hinglish:
        return 'Hindi + English (Hinglish)';
      case LanguageDialect.gujaratiEnglish:
        return 'Gujarati + English';
    }
  }
}

enum CorrectionMode {
  everyMistake,
  importantMistakes,
  feedbackLater;

  String get label {
    switch (this) {
      case CorrectionMode.everyMistake:
        return 'Correct Every Mistake';
      case CorrectionMode.importantMistakes:
        return 'Correct Important Mistakes';
      case CorrectionMode.feedbackLater:
        return "Don't Interrupt, Give Feedback Later";
    }
  }
}

enum ConversationStyle {
  normal,
  askQuestions,
  debate,
  rolePlay,
  storytelling,
  situationBased;

  String get label {
    switch (this) {
      case ConversationStyle.normal:
        return 'Normal Conversation';
      case ConversationStyle.askQuestions:
        return 'Ask Me Questions';
      case ConversationStyle.debate:
        return 'Debate';
      case ConversationStyle.rolePlay:
        return 'Role Play';
      case ConversationStyle.storytelling:
        return 'Storytelling';
      case ConversationStyle.situationBased:
        return 'Situation Based';
    }
  }
}

enum AiResponseStyle {
  shortSimple,
  natural,
  detailed,
  professional;

  String get label {
    switch (this) {
      case AiResponseStyle.shortSimple:
        return 'Short & Simple';
      case AiResponseStyle.natural:
        return 'Natural Conversation';
      case AiResponseStyle.detailed:
        return 'Detailed';
      case AiResponseStyle.professional:
        return 'Professional';
    }
  }
}

class SessionController extends GetxController {
  // Active Module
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
  final TextEditingController targetCompanyController = TextEditingController();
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
  final TextEditingController customTopicController = TextEditingController();
  final Rx<AiPersonality> selectedPersonality = AiPersonality.friendly.obs;
  final Rx<LanguageDialect> selectedDialect = LanguageDialect.english.obs;
  final Rx<CorrectionMode> selectedCorrectionMode =
      CorrectionMode.importantMistakes.obs;
  final Rx<ConversationStyle> selectedConversationStyle =
      ConversationStyle.normal.obs;
  final Rx<AiResponseStyle> selectedResponseStyle =
      AiResponseStyle.natural.obs;
  final Rx<DifficultyLevel> englishDifficulty = DifficultyLevel.intermediate.obs;

  // Loading state
  final RxBool isStarting = false.obs;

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

  Timer? _startTimer;

  void startPractice() {
    isStarting.value = true;
    final moduleName = selectedModule.value.title;
    final summary = summaryText;

    Get.showSnackbar(
      GetSnackBar(
        title: 'Starting $moduleName',
        message: 'Configured: $summary',
        icon: Icon(
          selectedModule.value.icon,
          color: Colors.white,
          size: 20,
        ),
        duration: const Duration(seconds: 3),
        backgroundColor: AppColors.primaryDark,
        borderRadius: 8,
        margin: const EdgeInsets.all(16),
        snackPosition: SnackPosition.BOTTOM,
      ),
    );

    _startTimer?.cancel();
    _startTimer = Timer(const Duration(milliseconds: 600), () {
      isStarting.value = false;
    });
  }

  @override
  void onClose() {
    _startTimer?.cancel();
    targetCompanyController.dispose();
    customTopicController.dispose();
    super.onClose();
  }
}
