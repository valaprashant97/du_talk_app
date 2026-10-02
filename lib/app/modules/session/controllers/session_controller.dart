import 'dart:async';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../../data/enums/practice_enums.dart';
import '../../../routes/app_routes.dart';

class SessionController extends GetxController {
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

  void startPractice() {
    isStarting.value = true;
    _startTimer?.cancel();
    _startTimer = Timer(const Duration(milliseconds: 300), () {
      isStarting.value = false;
      Get.toNamed(AppRoutes.interviewSession);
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
