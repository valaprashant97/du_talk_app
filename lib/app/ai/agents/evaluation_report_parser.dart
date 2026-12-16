import 'dart:convert';
import '../../core/utils/text_sanitizer.dart';
import '../../data/enums/practice_enums.dart';
import '../../data/models/transcript_message.dart';
import '../../modules/review_feedback/controllers/review_feedback_controller.dart';
import '../../services/evaluation_config.dart';
import '../../services/transcript_evaluator.dart'
    show
        SessionEvaluationResult,
        SkillAssessmentItem,
        TranscriptTextSummary,
        WeakAnswerUpgrade;

/// Shared JSON parser and validator for end-of-session text-based AI evaluations.
class EvaluationReportParser {
  EvaluationReportParser._();

  static SessionEvaluationResult? parse(
    String rawText,
    PracticeModule module, {
    required TranscriptTextSummary textSummary,
    List<String> expectedSelectedSkills = const [],
    List<String> untestedTopics = const [],
    List<TranscriptMessage> transcriptHistory = const [],
  }) {
    try {
      var cleaned = rawText
          .replaceAll(RegExp(r'<think>[\s\S]*?</think>'), '')
          .trim();
      final codeBlockMatch = RegExp(
        r'```(?:json)?\s*([\s\S]*?)\s*```',
      ).firstMatch(cleaned);
      if (codeBlockMatch != null && codeBlockMatch.group(1) != null) {
        cleaned = codeBlockMatch.group(1)!.trim();
      }

      final startIdx = cleaned.indexOf('{');
      final endIdx = cleaned.lastIndexOf('}');
      if (startIdx == -1 || endIdx == -1 || endIdx <= startIdx) {
        return null;
      }
      cleaned = cleaned.substring(startIdx, endIdx + 1);

      final decoded = jsonDecode(cleaned);
      if (decoded is! Map<String, dynamic>) return null;
      final data = decoded;

      final defs = EvaluationConfig.metricsForModule(module);
      final parsedScores = _extractMetricScores(data, defs);

      // Require at least half of the module's metrics to be present and valid
      // to treat the AI response as structurally valid.
      if (parsedScores.length < (defs.length / 2).ceil()) {
        return null;
      }

      final insufficientSet = _parseStringList(
        data,
        const ['insufficient_evidence_metrics', 'insufficient_evidence'],
      ).map((s) => s.toLowerCase()).toSet();

      final metrics = <FeedbackMetric>[];
      final insufficientMetrics = <String>[];

      for (final def in defs) {
        final hasScore = parsedScores.containsKey(def.name);
        final rawScore = parsedScores[def.name] ?? 0;
        final clampedScore = rawScore.clamp(0, def.maxMarks);
        final isInsufficient = !hasScore ||
            insufficientSet.contains(def.name.toLowerCase());

        if (isInsufficient) {
          insufficientMetrics.add(def.name);
        }

        final status = isInsufficient
            ? 'Insufficient Evidence'
            : EvaluationConfig.statusForScore(clampedScore, def.maxMarks);

        metrics.add(
          FeedbackMetric(
            title: def.name,
            score: clampedScore,
            maxScore: def.maxMarks,
            icon: FeedbackMetric.iconForTitle(def.name),
            status: status,
          ),
        );
      }

      // Always calculate overall score in Dart as the exact sum of metric marks.
      final overallScore = metrics.fold<int>(0, (sum, m) => sum + m.score);
      final overallGrade = EvaluationConfig.gradeForTotalScore(overallScore);

      final rawSummary = TextSanitizer.sanitize(
        data['summary']?.toString().trim() ?? '',
        enforceSentenceLimit: false,
        stripOpener: false,
      );
      final summary = rawSummary.isNotEmpty
          ? rawSummary
          : 'Evaluated ${textSummary.userTurnCount} user responses (${textSummary.totalUserWords} words) with an overall score of $overallScore/100 ($overallGrade).';

      final keyStrengths = _parseStringList(
        data,
        const ['key_strengths', 'strengths'],
      );
      final areasToImprove = _parseStringList(
        data,
        const ['areas_to_improve', 'improvements'],
      );
      final importantTips = _parseStringList(
        data,
        const ['important_tips', 'improvement_tips', 'tips', 'next_steps'],
      );

      for (final metricName in insufficientMetrics) {
        final alreadyMentioned = areasToImprove.any(
          (a) => a.toLowerCase().contains(metricName.toLowerCase()),
        );
        if (!alreadyMentioned) {
          areasToImprove.add(
            'Insufficient conversation evidence to fully evaluate $metricName.',
          );
        }
      }

      if (keyStrengths.isEmpty) {
        keyStrengths.add(
          'Completed ${textSummary.userTurnCount} conversation turns totaling ${textSummary.totalUserWords} words.',
        );
      }
      if (areasToImprove.isEmpty) {
        areasToImprove.add(
          'Expand answers with more specific examples and details.',
        );
      }
      if (importantTips.isEmpty) {
        importantTips.add(
          'Write 2 to 3 complete, focused sentences for each question to strengthen your evaluation.',
        );
      }

      final skillAssessments = _parseSkillAssessments(
        data,
        expectedSelectedSkills,
        untestedTopics,
      );
      final strongAnswers = _parseStringList(data, const ['strong_answers']);
      final weakUpgrades = _parseWeakAnswerUpgrades(data);

      return SessionEvaluationResult(
        overallScore: overallScore,
        overallGrade: overallGrade,
        summary: summary,
        metrics: metrics,
        keyStrengths: keyStrengths,
        areasToImprove: areasToImprove,
        improvementTips: importantTips,
        insufficientEvidenceMetrics: insufficientMetrics,
        improvedSampleAnswer: data['improved_sample_answer']?.toString().trim(),
        nextSteps: importantTips,
        skillAssessments: skillAssessments,
        strongAnswers: strongAnswers,
        weakAnswerUpgrades: weakUpgrades,
      );
    } catch (_) {
      return null;
    }
  }

  /// Extracts a canonical-keyed map of `{metricName: integerScore}` from either
  /// a JSON object (`metrics: {"Grammar": 17}`) or a JSON list (`metrics: [{"title": "Grammar", "score": 17}]`).
  static Map<String, int> _extractMetricScores(
    Map<String, dynamic> data,
    List<EvaluationMetricDefinition> defs,
  ) {
    final canonicalByLower = <String, String>{
      for (final d in defs) d.name.toLowerCase(): d.name,
    };
    final result = <String, int>{};

    final rawMetrics = data['metrics'];
    if (rawMetrics is Map) {
      for (final entry in rawMetrics.entries) {
        final canonical =
            canonicalByLower[entry.key.toString().trim().toLowerCase()];
        if (canonical == null || result.containsKey(canonical)) continue;
        final parsed = _parseIntScore(entry.value);
        if (parsed != null) {
          result[canonical] = parsed;
        }
      }
    } else if (rawMetrics is List) {
      for (final item in rawMetrics) {
        if (item is! Map) continue;
        final title = (item['title'] ?? item['name'] ?? item['metric'] ?? '')
            .toString()
            .trim()
            .toLowerCase();
        final canonical = canonicalByLower[title];
        if (canonical == null || result.containsKey(canonical)) continue;
        final parsed = _parseIntScore(item['score'] ?? item['marks']);
        if (parsed != null) {
          result[canonical] = parsed;
        }
      }
    }

    // Also allow top-level metric keys as fallback if metrics object was flattened.
    if (result.isEmpty) {
      for (final entry in data.entries) {
        final canonical =
            canonicalByLower[entry.key.toString().trim().toLowerCase()];
        if (canonical == null || result.containsKey(canonical)) continue;
        final parsed = _parseIntScore(entry.value);
        if (parsed != null) {
          result[canonical] = parsed;
        }
      }
    }

    return result;
  }

  static int? _parseIntScore(dynamic raw) {
    if (raw is int) return raw;
    if (raw is num) return raw.round();
    if (raw is String) {
      final cleaned = raw.trim().split('/').first.trim();
      final numVal = num.tryParse(cleaned);
      return numVal?.round();
    }
    return null;
  }

  static List<String> _parseStringList(
    Map<String, dynamic> data,
    List<String> keys,
  ) {
    for (final k in keys) {
      final raw = data[k];
      if (raw is List) {
        return raw
            .map(
              (e) => TextSanitizer.sanitize(
                e?.toString() ?? '',
                enforceSentenceLimit: false,
                stripOpener: false,
              ).trim(),
            )
            .where((s) => s.isNotEmpty)
            .toList();
      }
    }
    return [];
  }

  static List<SkillAssessmentItem> _parseSkillAssessments(
    Map<String, dynamic> data,
    List<String> expectedSelectedSkills,
    List<String> untestedTopics,
  ) {
    final untestedLower =
        untestedTopics.map((t) => t.trim().toLowerCase()).toSet();
    final items = <SkillAssessmentItem>[];
    final raw = data['selected_skills'];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is! Map) continue;
        final skill = entry['skill']?.toString().trim() ?? '';
        if (skill.isEmpty) continue;
        final isUntested = untestedLower.contains(skill.toLowerCase());
        final assessed = !isUntested && entry['assessed'] == true;
        final score = assessed ? _parseIntScore(entry['score']) : null;
        final note = isUntested
            ? 'not assessed'
            : (entry['note']?.toString().trim() ??
                (assessed ? 'Assessed' : 'not assessed'));
        items.add(
          SkillAssessmentItem(
            skill: skill,
            assessed: assessed,
            score: score?.clamp(0, 100),
            note: note,
          ),
        );
      }
    }

    for (final expected in expectedSelectedSkills) {
      final exists = items.any(
        (s) => s.skill.toLowerCase() == expected.toLowerCase(),
      );
      if (!exists) {
        items.add(
          SkillAssessmentItem(
            skill: expected,
            assessed: false,
            score: null,
            note: 'not assessed',
          ),
        );
      }
    }
    return items;
  }

  static List<WeakAnswerUpgrade> _parseWeakAnswerUpgrades(
    Map<String, dynamic> data,
  ) {
    final upgrades = <WeakAnswerUpgrade>[];
    final raw = data['weak_answers'];
    if (raw is List) {
      for (final entry in raw) {
        if (entry is! Map) continue;
        final weak = entry['weak_point']?.toString().trim() ?? '';
        final better = entry['better_version']?.toString().trim() ?? '';
        if (weak.isNotEmpty || better.isNotEmpty) {
          upgrades.add(
            WeakAnswerUpgrade(weakPoint: weak, betterVersion: better),
          );
        }
      }
    }
    return upgrades;
  }
}
