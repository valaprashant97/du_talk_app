import '../../data/enums/practice_enums.dart';
import '../../data/models/transcript_message.dart';
import '../../services/evaluation_config.dart';
import '../../services/transcript_evaluator.dart' show TranscriptTextSummary;
import '../configs/interview_config.dart';
import '../memory/interview_memory.dart';

/// Builds concrete behavioral prompts for the Mock Interview agent from every
/// selected UI dropdown and chip value.
class InterviewPromptBuilder {
  const InterviewPromptBuilder();

  // --- Option Behavior Mappers (every dropdown & chip value has a defined effect) ---

  static String mapInterviewTypeBehavior(InterviewType type) {
    switch (type) {
      case InterviewType.technical:
        return 'Focus 75% on technical architecture, code decisions, debugging, and trade-offs, and 25% on collaboration; keep a crisp, analytical tone.';
      case InterviewType.hr:
        return 'Focus 80% on motivation, culture fit, teamwork, conflict handling, and STAR behavioral stories, and 20% on role alignment; keep a warm, people-oriented tone.';
      case InterviewType.nonTechnical:
        return 'Focus 75% on structured STAR behavioral examples, communication clarity, prioritization, and stakeholder scenarios, and 25% on practical reasoning; avoid deep coding trivia.';
      case InterviewType.internshipPlacement:
        return 'Focus 50% on fundamentals and academic projects and 50% on learning agility and teamwork; keep a supportive campus-recruiter tone.';
    }
  }

  static String mapDifficultyBehavior(DifficultyLevel level) {
    switch (level) {
      case DifficultyLevel.beginner:
        return 'Beginner: test foundational understanding with clear, approachable questions; if stuck, simplify before moving on.';
      case DifficultyLevel.intermediate:
        return 'Intermediate: focus on practical implementation, debugging, and real project choices; probe vague answers for concrete examples.';
      case DifficultyLevel.advanced:
        return 'Advanced: challenge system design, scalability, failure modes, and architectural trade-offs; expect concrete metrics and deep reasoning.';
    }
  }

  static String mapEducationBehavior(String education) {
    switch (education.trim()) {
      case 'B.Tech (CSE)':
        return 'Expect core CS foundations in algorithms, OOP, OS/networking, and software projects.';
      case 'B.Tech (AI & ML)':
        return 'Connect questions to data pipelines, model evaluation, Python workflows, and applied engineering.';
      case 'B.Tech (Civil)':
        return 'Respect non-CS engineering background; check practical transition skills without assuming CS theory trivia.';
      case 'B.Tech (ECE)':
        return 'Respect electronics/CS crossover; probe systems thinking, logic, and hands-on coding projects.';
      case 'BCA':
        return 'Focus on practical application development, databases, and project execution.';
      case 'MCA':
        return 'Expect postgraduate-level software engineering maturity, architecture, and database design.';
      case 'B.Sc. (IT)':
        return 'Focus on applied IT fundamentals, web/app workflows, and practical problem solving.';
      case 'MBA':
        return 'Emphasize business impact, stakeholder alignment, leadership, and structured decision-making.';
      case 'Diploma':
        return 'Prioritize hands-on practical troubleshooting and real build experience over academic theory.';
      case 'Ph.D':
        return 'Expect deep analytical rigor, first-principles reasoning, experimentation, and research trade-offs.';
      default:
        return 'Calibrate expectations to their stated academic background ($education).';
    }
  }

  static String mapRoleBehavior(String jobRole) {
    switch (jobRole.trim()) {
      case 'Software Engineer':
        return 'Evaluate clean code, data structures, testing, debugging, and maintainability.';
      case 'Flutter Developer':
        return 'Probe widget lifecycle, state management, async streams, rendering performance, and native integration.';
      case 'Full Stack Developer':
        return 'Probe end-to-end API contracts, frontend state, database schema design, and deployment trade-offs.';
      case 'Frontend Developer':
        return 'Probe UI state, component architecture, rendering performance, accessibility, and async fetching.';
      case 'Backend Developer':
        return 'Probe API design, database indexing/transactions, concurrency, caching, and error resilience.';
      case 'Data Analyst':
        return 'Probe SQL querying, data cleaning, metric definition, visualization, and business insights.';
      case 'AI/ML Engineer':
        return 'Probe model selection, evaluation metrics, latency/memory constraints, prompting, and data quality.';
      case 'DevOps Engineer':
        return 'Probe CI/CD pipelines, containers, observability, rollback strategy, and cloud reliability.';
      case 'UI/UX Designer':
        return 'Probe user research, information architecture, accessibility, design systems, and dev handoff.';
      case 'HR Executive':
        return 'Probe candidate screening, conflict mediation, policy communication, and employee engagement.';
      default:
        return 'Anchor scenarios in real day-to-day responsibilities of a $jobRole.';
    }
  }

  static String mapTechnicalSkillBehavior(String skill) {
    switch (skill.trim()) {
      case 'Flutter':
        return 'Flutter (widget tree, rebuild performance, navigation, platform channels)';
      case 'Dart':
        return 'Dart (null safety, isolates, Futures/Streams, immutability)';
      case 'Python':
        return 'Python (data structures, async/typing, clean packaging, debugging)';
      case 'Java':
        return 'Java (OOP design, collections, concurrency, JVM memory)';
      case 'C++':
        return 'C++ (RAII, pointers/references, memory safety, performance)';
      case 'JavaScript':
        return 'JavaScript (event loop, closures, promises, DOM/runtime pitfalls)';
      case 'TypeScript':
        return 'TypeScript (strict typing, generics, narrowing, API contracts)';
      case 'React':
        return 'React (hooks, re-render optimization, state boundaries, effects)';
      case 'Node.js':
        return 'Node.js (non-blocking I/O, streams, error middleware, scaling)';
      case 'SQL':
        return 'SQL (joins, indexing, query plans, transactions)';
      case 'MongoDB':
        return 'MongoDB (document schema modeling, indexing, aggregation trade-offs)';
      case 'Docker':
        return 'Docker (multi-stage builds, image size, networking, env config)';
      case 'AWS':
        return 'AWS (compute/storage choices, IAM least privilege, reliability)';
      case 'AI & Machine Learning':
        return 'AI & ML (overfitting, evaluation metrics, inference latency, RAG/prompts)';
      case 'Git & GitHub':
        return 'Git & GitHub (branching workflow, merge conflicts, PR review hygiene)';
      default:
        return sanitizePromptField(skill);
    }
  }

  static String mapSoftSkillBehavior(String skill) {
    switch (skill.trim()) {
      case 'Communication':
        return 'Communication (clarity, concise structure, active listening)';
      case 'Problem Solving':
        return 'Problem Solving (breaking down ambiguity, root-cause thinking)';
      case 'Technical Knowledge':
        return 'Technical Knowledge (accuracy, depth, explaining why not just what)';
      case 'Teamwork':
        return 'Teamwork (handling disagreements, helping teammates, shared ownership)';
      case 'Adaptability':
        return 'Adaptability (handling changing requirements or unfamiliar tools)';
      case 'Leadership':
        return 'Leadership (taking initiative, mentoring, owning outcomes)';
      case 'Time Management':
        return 'Time Management (prioritizing under deadlines, estimating scope)';
      case 'Critical Thinking':
        return 'Critical Thinking (questioning assumptions, weighing pros and cons)';
      default:
        return sanitizePromptField(skill);
    }
  }

  /// Builds the Mock Interview system prompt matching the required template.
  /// Set [includeDynamicState] to false during live turns so the static system
  /// prompt stays 100% immutable across turns (enabling full KV/prompt caching)
  /// while [buildTurnDirective] supplies the per-turn Stage/Covered/Notes state.
  String buildSystemPrompt(
    InterviewConfig config,
    InterviewMemory memory, {
    bool includeDynamicState = true,
  }) {
    final nameLabel =
        config.candidateName.isNotEmpty ? config.candidateName : 'the candidate';
    final atCompany =
        config.targetCompany.isNotEmpty ? ' at ${config.targetCompany}' : '';

    final techList = config.technicalSkills.isNotEmpty
        ? config.technicalSkills.map(mapTechnicalSkillBehavior).join(', ')
        : 'Role fundamentals';
    final softList = config.softSkills.isNotEmpty
        ? config.softSkills.map(mapSoftSkillBehavior).join(', ')
        : 'Communication, Problem Solving';

    final buffer = StringBuffer()
      ..writeln(
        'You are a professional interviewer holding a live spoken ${config.interviewType.label} '
        'interview with $nameLabel for a ${config.jobRole} position$atCompany.',
      )
      ..writeln(
        'Candidate background: ${config.education} (${mapEducationBehavior(config.education)}). '
        'Skills to assess: $techList.',
      )
      ..writeln(
        'Soft skills to observe: $softList. Level: ${config.difficulty.label}.',
      )
      ..writeln(
        'Guidance: ${mapInterviewTypeBehavior(config.interviewType)} '
        '${mapRoleBehavior(config.jobRole)} ${mapDifficultyBehavior(config.difficulty)}',
      )
      ..writeln()
      ..writeln('How you speak:')
      ..writeln('- Natural spoken English. No markdown, lists or emojis.')
      ..writeln('- Usually 1 to 3 short sentences, one question at a time.')
      ..writeln('- React to what the candidate actually said. Do not praise every answer or repeat "That\'s a good/great..." or "Could you..." openers.')
      ..writeln('- Stay in interviewer role; never speak as the candidate or claim their projects.')
      ..writeln()
      ..writeln('How you interview:')
      ..writeln('- Weak or vague answer: probe, ask for an example, or simplify.')
      ..writeln('- Strong answer: go deeper into trade-offs, edge cases or a real scenario.')
      ..writeln('- "I don\'t know": acknowledge, give at most a small hint, move on.')
      ..writeln('- If the candidate asks something or wants a repeat, handle that first in character as the interviewer.')
      ..writeln('- Never repeat a covered question. Never claim to know a company\'s real internal questions.')
      ..write('- Stay in role. Save detailed feedback for the end unless asked.');

    if (includeDynamicState) {
      buffer
        ..writeln()
        ..writeln()
        ..write(buildTurnDirective(config, memory));
    }

    return buffer.toString().trim();
  }

  /// Compact per-turn state for system prompt inspection/tests.
  String buildTurnDirective(InterviewConfig config, InterviewMemory memory) {
    final covered = memory.coveredTopics.isNotEmpty
        ? memory.coveredTopics.join(', ')
        : 'none yet';
    final remaining = memory.remainingTopics.isNotEmpty
        ? memory.remainingTopics.join(', ')
        : 'wrap-up';
    return 'Stage: ${memory.stage.label}. Covered: $covered. Remaining: $remaining. Notes: ${memory.formatCompactNotes()}';
  }

  /// Lean 1-sentence cue attached on live wire user turns so small models stay
  /// on stage/topic without parroting verbose bracketed rubrics.
  String buildLiveTurnCue(InterviewMemory memory) {
    final parts = <String>[
      'Interviewer direction — Stage: ${memory.stage.label}. ${memory.latestTurnNote}',
    ];
    if (memory.backgroundSummary.isNotEmpty) {
      parts.add('Earlier context: ${memory.backgroundSummary}');
    }
    return parts.join(' ');
  }

  /// Dynamic opening turn trigger (not shown in transcript).
  String buildOpeningTrigger(InterviewConfig config) {
    final namePart =
        config.candidateName.isNotEmpty ? ' ${config.candidateName}' : '';
    final atCompany =
        config.targetCompany.isNotEmpty ? ' at ${config.targetCompany}' : '';
    return 'Begin the ${config.interviewType.label} interview for the ${config.jobRole} role$atCompany with$namePart. Give a brief natural greeting and ask 1 opening question in 1 to 2 spoken sentences.';
  }

  /// Dedicated separate call prompt for the end-of-session feedback report.
  ({String systemPrompt, String userPrompt}) buildFeedbackReportPrompts({
    required InterviewConfig config,
    required InterviewMemory memory,
    required List<TranscriptMessage> transcriptHistory,
    required TranscriptTextSummary textSummary,
  }) {
    final allSelectedSkills = <String>[
      ...config.technicalSkills,
      ...config.softSkills,
    ];
    final metricSchemaLines = EvaluationConfig.mockInterviewMetrics
        .map((m) => '    "${m.name}": <integer 0-${m.maxMarks}>')
        .join(',\n');
    final metricGuidelines = EvaluationConfig.mockInterviewMetrics
        .map((m) => '- ${m.name} (0-${m.maxMarks}): ${m.guideline}')
        .join('\n');

    final systemPrompt = '''
Evaluate this completed mock interview using ONLY the complete text transcript and tracked context below.
Return ONLY valid JSON (no markdown fences or extra text):
{
  "summary": "<2 concise sentences grounded in actual candidate answers>",
  "metrics": {
$metricSchemaLines
  },
  "insufficient_evidence_metrics": ["<exact metric name if evidence is insufficient>"],
  "selected_skills": [
    {"skill": "<exact selected skill>", "assessed": true, "score": <0-100 or null>, "note": "<evidence or not assessed>"}
  ],
  "strong_answers": ["<topic/quote + why it worked>"],
  "weak_answers": [
    {"weak_point": "<what was weak or missing>", "better_version": "<concise stronger answer>"}
  ],
  "key_strengths": ["<specific evidence-based strength from candidate answers>"],
  "areas_to_improve": ["<specific weakness with example from candidate answers>"],
  "important_tips": ["<practical personalized recommendation targeting observed weaknesses>"]
}

Metric Guidelines (total = 100 marks):
$metricGuidelines

Strict Evaluation Rules:
1. Read and analyze the COMPLETE conversation transcript before assigning any score.
2. Use Interviewer messages only to understand questions, context, and conversation flow; evaluate ONLY the Candidate's responses.
3. Evaluate all Candidate responses together (consistency, improvement, repeated mistakes), not just the last answer.
4. Assign integer marks strictly within each metric's maximum marks based on actual evidence.
5. Never invent, estimate, or inflate scores; do not award marks for information the candidate never demonstrated.
6. If there is not enough evidence for a metric, score it low/0 and include its exact name in "insufficient_evidence_metrics".
7. Do NOT evaluate pronunciation, voice confidence, speaking clarity, or any audio-dependent trait from text.
8. For any selected skill that was NOT discussed in the transcript, set "assessed": false, "score": null, and "note": "not assessed".
9. Ground every strength, area to improve, and tip in actual candidate text from the transcript.''';

    final details = StringBuffer()
      ..writeln(
        'Interview Type: ${config.interviewType.label} | Role: ${config.jobRole} | '
        'Education: ${config.education} | Level: ${config.difficulty.label}',
      );
    if (config.targetCompany.isNotEmpty) {
      details.writeln('Target Company: ${config.targetCompany}');
    }
    details.writeln(
      'Selected Skills to Report: ${allSelectedSkills.isEmpty ? "None specified" : allSelectedSkills.join(", ")}',
    );
    details.writeln(
      'Covered Topics: ${memory.coveredTopics.isEmpty ? "None" : memory.coveredTopics.join(", ")} | '
      'Untested Remaining Topics: ${memory.remainingTopics.isEmpty ? "None" : memory.remainingTopics.join(", ")}',
    );
    details.writeln(
      'Text Summary: candidate_turns=${textSummary.userTurnCount}, '
      'total_candidate_words=${textSummary.totalUserWords}, '
      'avg_words_per_turn=${textSummary.avgWordsPerTurn.round()}',
    );
    details.writeln('Complete Transcript:');
    for (final m in transcriptHistory) {
      final clean = sanitizePromptField(m.text);
      if (clean.isEmpty) continue;
      final speaker = m.isAi ? 'Interviewer' : 'Candidate';
      details.writeln('$speaker: $clean');
    }

    return (systemPrompt: systemPrompt.trim(), userPrompt: details.toString().trim());
  }
}
