import 'package:flutter/material.dart';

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

enum CoachVoiceGender {
  male,
  female,
}
