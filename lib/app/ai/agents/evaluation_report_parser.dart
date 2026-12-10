import 'dart:convert';
import '../../core/utils/text_sanitizer.dart';
import '../../data/enums/practice_enums.dart';
import '../../data/models/transcript_message.dart';
import '../../modules/review_feedback/controllers/review_feedback_controller.dart';
import '../../services/transcript_evaluator.dart'
    show
        SessionEvaluationResult,
        SkillAssessmentItem,
        SpeakingMetricsSummary,
        TranscriptEvaluator,
        WeakAnswerUpgrade;

/// Shared JSON parser for end-of-session AI evaluation responses.
class EvaluationReportParser {
  EvaluationReportParser._();

  static SessionEvaluationResult? parse(
    String rawText,
    PracticeModule module, {
    required SpeakingMetricsSummary speakingMetrics,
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
      if (startIdx != -1 && endIdx != -1 && endIdx > startIdx) {
        cleaned = cleaned.substring(startIdx, endIdx + 1);
      }

      final data = jsonDecode(cleaned) as Map<String, dynamic>;
      final rawScore = data['overall_score'];
      final parsedScore = rawScore is num
          ? rawScore
          : num.tryParse(rawScore?.toString() ?? '');
      if (parsedScore == null) return null;
      final overallScore = parsedScore.toInt().clamp(0, 100);

      final rawGrade = data['overall_grade']?.toString().trim() ?? '';
      final overallGrade = rawGrade.isNotEmpty
          ? rawGrade
          : (overallScore >= 90
              ? 'Excellent'
              : (overallScore >= 75
                  ? 'Strong'
                  : (overallScore >= 60 ? 'Good' : 'Developing')));

      final summary = TextSanitizer.sanitize(
        data['summary']?.toString().trim() ?? '',
        enforceSentenceLimit: false,
        stripOpener: false,
      );

      final metrics = <FeedbackMetric>[];
      final rawMetrics = data['metrics'];
      if (rawMetrics is List && rawMetrics.isNotEmpty) {
        for (final item in rawMetrics) {
          if (item is Map) {
            final title = item['title']?.toString() ?? '';
            final itemScoreRaw = item['score'];
            final itemScoreNum = itemScoreRaw is num
                ? itemScoreRaw
                : num.tryParse(itemScoreRaw?.toString() ?? '');
            final score = (itemScoreNum?.toInt() ?? overallScore).clamp(0, 100);
            final status = item['status']?.toString() ??
                (score >= 90
                    ? 'Excellent'
                    : (score >= 75
                        ? 'Strong'
                        : (score >= 60 ? 'Good' : 'Needs Improvement')));
            metrics.add(
              FeedbackMetric(
                title: title,
                score: score,
                icon: FeedbackMetric.iconForTitle(title),
                status: status,
              ),
            );
          }
        }
      } else {
        int scoreOr(String key) {
          final v = data[key];
          final parsed = v is num ? v : num.tryParse(v?.toString() ?? '');
          return (parsed?.toInt() ?? overallScore).clamp(0, 100);
        }

        metrics.addAll(
          TranscriptEvaluator.buildMetricsFromCoreScores(
            module: module,
            overallScore: overallScore,
            communication: scoreOr('communication'),
            fluency: scoreOr('fluency'),
            grammar: scoreOr('grammar'),
            confidence: scoreOr('confidence'),
            technicalRelevance: scoreOr('technical_relevance'),
            speakingMetrics: speakingMetrics,
          ),
        );
      }

      if (metrics.isEmpty) return null;

      List<String> parseList(List<String> keys) {
        for (final k in keys) {
          final raw = data[k];
          if (raw is List) {
            return raw
                .map(
                  (e) => TextSanitizer.sanitize(
                    e.toString(),
                    enforceSentenceLimit: false,
                    stripOpener: false,
                  ),
                )
                .where((s) => s.isNotEmpty)
                .toList();
          }
        }
        return const [];
      }

      final strengths = parseList(['strengths', 'key_strengths']);
      final areas = parseList(['improvements', 'areas_to_improve']);
      final nextSteps = parseList(['next_steps', 'improvement_tips']);
      final strongAnswers = parseList(['strong_answers']);

      final weakUpgrades = <WeakAnswerUpgrade>[];
      final rawWeak = data['weak_answers'];
      if (rawWeak is List) {
        for (final item in rawWeak) {
          if (item is Map) {
            final weakPoint = TextSanitizer.sanitize(
              item['weak_point']?.toString() ?? '',
              enforceSentenceLimit: false,
              stripOpener: false,
            );
            final betterVersion = TextSanitizer.sanitize(
              item['better_version']?.toString() ?? '',
              enforceSentenceLimit: false,
              stripOpener: false,
            );
            if (weakPoint.isNotEmpty || betterVersion.isNotEmpty) {
              weakUpgrades.add(
                WeakAnswerUpgrade(
                  weakPoint: weakPoint,
                  betterVersion: betterVersion,
                ),
              );
            }
          }
        }
      }

      final parsedSkills = <SkillAssessmentItem>[];
      final rawSkills = data['selected_skills'];
      final transcriptCorpus =
          transcriptHistory.map((m) => m.text.toLowerCase()).join(' ');
      final untestedLower = untestedTopics.map((t) => t.toLowerCase()).toSet();

      if (rawSkills is List) {
        for (final item in rawSkills) {
          if (item is Map) {
            final skill = item['skill']?.toString().trim() ?? '';
            if (skill.isEmpty) continue;
            final rawAssessed = item['assessed'] == true;
            final lowerSkill = skill.toLowerCase();
            final explicitlyUntested = untestedLower.contains(lowerSkill) &&
                !transcriptCorpus.contains(lowerSkill);
            final assessed = rawAssessed && !explicitlyUntested;
            final score = assessed
                ? (item['score'] as num?)?.toInt().clamp(0, 100)
                : null;
            final rawNote = TextSanitizer.sanitize(
              item['note']?.toString() ?? '',
              enforceSentenceLimit: false,
              stripOpener: false,
            );
            parsedSkills.add(
              SkillAssessmentItem(
                skill: skill,
                assessed: assessed,
                score: score,
                note: assessed
                    ? (rawNote.isNotEmpty ? rawNote : 'Assessed in interview')
                    : 'not assessed',
              ),
            );
          }
        }
      }

      // Guarantee every selected skill appears in the report (marking missing ones "not assessed")
      for (final expected in expectedSelectedSkills) {
        final exists = parsedSkills.any(
          (s) => s.skill.toLowerCase() == expected.toLowerCase(),
        );
        if (!exists) {
          parsedSkills.add(
            SkillAssessmentItem(
              skill: expected,
              assessed: false,
              score: null,
              note: 'not assessed',
            ),
          );
        }
      }

      final sampleUpgrade = TextSanitizer.sanitize(
        data['improved_sample_answer']?.toString() ?? '',
        enforceSentenceLimit: false,
        stripOpener: false,
      );

      final enrichedStrengths = <String>[
        ...strengths,
        for (final s in strongAnswers)
          if (!strengths.contains(s)) 'Strong Answer: $s',
      ];

      final enrichedAreas = <String>[
        ...areas,
        for (final sk in parsedSkills)
          if (!sk.assessed) '${sk.skill}: not assessed',
      ];

      final tips = <String>[
        if (sampleUpgrade.isNotEmpty) 'Sample Answer Upgrade: $sampleUpgrade',
        for (final w in weakUpgrades)
          if (w.betterVersion.isNotEmpty)
            'Better Answer (${w.weakPoint}): ${w.betterVersion}',
        ...nextSteps,
      ];

      return SessionEvaluationResult(
        overallScore: overallScore,
        overallGrade: overallGrade,
        summary: summary,
        metrics: metrics,
        keyStrengths: enrichedStrengths,
        areasToImprove: enrichedAreas,
        improvementTips: tips,
        improvedSampleAnswer: sampleUpgrade.isNotEmpty
            ? sampleUpgrade
            : (weakUpgrades.isNotEmpty ? weakUpgrades.first.betterVersion : null),
        nextSteps: nextSteps,
        skillAssessments: parsedSkills,
        strongAnswers: strongAnswers,
        weakAnswerUpgrades: weakUpgrades,
      );
    } catch (_) {
      return null;
    }
  }
}
