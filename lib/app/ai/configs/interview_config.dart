import '../../data/enums/practice_enums.dart';
import '../../modules/session/controllers/session_controller.dart';

/// Sanitizes prompt interpolation inputs so braces/brackets never reach prompts.
String sanitizePromptField(String? value) {
  if (value == null) return '';
  return value
      .replaceAll(RegExp(r'[\{\}\[\]<>]'), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

/// Resolves the student's display name from profile; returns empty string when unset.
/// Only the student's name may ever be read from profile for AI prompts.
String resolveStudentName(String? rawProfileName) {
  final clean = sanitizePromptField(rawProfileName);
  if (clean.isEmpty) return '';
  final lower = clean.toLowerCase();
  if (lower == 'student user' ||
      lower == 'not set' ||
      lower == 'not specified' ||
      lower == '-') {
    return '';
  }
  return clean;
}

/// Typed configuration for the Mock Interview agent, built exclusively from
/// the session setup screen plus the student's name only.
class InterviewConfig {
  final String candidateName;
  final String education;
  final InterviewType interviewType;
  final String jobRole;
  final String targetCompany;
  final List<String> technicalSkills;
  final List<String> softSkills;
  final DifficultyLevel difficulty;
  final int totalTargetTurns;

  InterviewConfig({
    String? candidateName,
    String? education,
    this.interviewType = InterviewType.technical,
    String? jobRole,
    String? targetCompany,
    List<String> technicalSkills = const [],
    List<String> softSkills = const [],
    this.difficulty = DifficultyLevel.intermediate,
    this.totalTargetTurns = 8,
  })  : candidateName = resolveStudentName(candidateName),
        education = _resolveEducation(education),
        jobRole = _resolveJobRole(jobRole),
        targetCompany = sanitizePromptField(targetCompany),
        technicalSkills = List.unmodifiable(
          technicalSkills
              .map(sanitizePromptField)
              .where((s) => s.isNotEmpty),
        ),
        softSkills = List.unmodifiable(
          softSkills
              .map(sanitizePromptField)
              .where((s) => s.isNotEmpty),
        );

  static String _resolveEducation(String? raw) {
    final clean = sanitizePromptField(raw);
    if (clean.isEmpty || clean.toLowerCase() == 'not specified' || clean == '-') {
      return 'Not specified';
    }
    return clean;
  }

  static String _resolveJobRole(String? raw) {
    final clean = sanitizePromptField(raw);
    return clean.isEmpty ? 'Software Engineer' : clean;
  }

  /// Constructs an [InterviewConfig] from [SessionController] setup fields and
  /// ONLY [candidateName] from profile. Never reads education/role/skills from profile.
  factory InterviewConfig.fromSession(
    SessionController? session, {
    String? candidateName,
    int totalTargetTurns = 8,
  }) {
    return InterviewConfig(
      candidateName: candidateName,
      education: session?.selectedEducation.value,
      interviewType:
          session?.selectedInterviewType.value ?? InterviewType.technical,
      jobRole: session?.targetJobRole.value,
      targetCompany: session?.targetCompanyController.text,
      technicalSkills:
          session?.selectedTechnicalSkills.toList() ?? const <String>[],
      softSkills: session?.selectedSoftSkills.toList() ?? const <String>[],
      difficulty: session?.mockDifficulty.value ?? DifficultyLevel.intermediate,
      totalTargetTurns: totalTargetTurns,
    );
  }
}
