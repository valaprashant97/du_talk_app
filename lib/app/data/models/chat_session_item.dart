import 'dart:convert';
import '../../core/utils/date_time_utils.dart';
import '../enums/practice_enums.dart';

class ChatSessionItem {
  final String id;
  final String title;
  final PracticeModule module;
  final DateTime updatedAt;
  final DateTime? startTime;
  final DateTime? endTime;

  final int? score;
  final int? messageCount;
  final String? summary;
  final List<String>? strengths;
  final List<String>? areasToImprove;

  const ChatSessionItem({
    required this.id,
    required this.title,
    required this.module,
    required this.updatedAt,
    this.startTime,
    this.endTime,
    this.score,
    this.messageCount,
    this.summary,
    this.strengths,
    this.areasToImprove,
  });

  Duration get duration {
    if (startTime != null && endTime != null) {
      return endTime!.difference(startTime!);
    }
    return Duration.zero;
  }

  String get formattedStartTime => DateTimeUtils.formatTime(startTime);
  String get formattedEndTime => DateTimeUtils.formatTime(endTime);
  String get formattedDuration => DateTimeUtils.formatDurationReadable(duration);
  String get formattedTimeRange => DateTimeUtils.formatTimeRange(startTime, endTime);
  String get formattedDate => DateTimeUtils.formatDate(updatedAt);
  String get formattedRelativeDate => DateTimeUtils.formatRelativeDateTime(updatedAt);

  int get sessionScore {
    if (score != null) return score!;
    // Deterministic fallback score based on title & duration
    final seed = title.codeUnits.fold(0, (sum, c) => sum + c);
    final base = (module == PracticeModule.englishConversation) ? 84 : 80;
    return (base + (seed % 12) - 4).clamp(65, 96);
  }

  String get formattedScore => '$sessionScore/100';

  int get sessionMessageCount {
    if (messageCount != null) return messageCount!;
    final minutes = duration.inMinutes;
    if (minutes <= 0) return 14;
    return (minutes * 1.1 + 8).round().clamp(10, 35);
  }

  String get sessionSummary {
    if (summary != null && summary!.isNotEmpty) return summary!;
    if (module == PracticeModule.englishConversation) {
      return 'Spoke with good confidence and conversational pacing. Handled topic nuances with clarity and steady flow.';
    } else {
      return 'Demonstrated solid domain preparation and structured reasoning with clear communication of technical concepts.';
    }
  }

  List<String> get sessionStrengths {
    if (strengths != null && strengths!.isNotEmpty) return strengths!;
    if (module == PracticeModule.englishConversation) {
      return const [
        'Good speaking confidence and rhythm',
        'Clear sentence formation and comprehension',
      ];
    } else {
      return const [
        'Good technical knowledge and domain depth',
        'Relevant and structured answers',
      ];
    }
  }

  List<String> get sessionAreasToImprove {
    if (areasToImprove != null && areasToImprove!.isNotEmpty) return areasToImprove!;
    if (module == PracticeModule.englishConversation) {
      return const [
        'Reduce filler words during transitions',
        'Improve vocabulary variety and descriptive idioms',
      ];
    } else {
      return const [
        'Improve answer structure with STAR framework',
        'Give more concise responses on edge cases',
      ];
    }
  }

  ChatSessionItem copyWith({
    String? id,
    String? title,
    PracticeModule? module,
    DateTime? updatedAt,
    DateTime? startTime,
    DateTime? endTime,
    int? score,
    int? messageCount,
    String? summary,
    List<String>? strengths,
    List<String>? areasToImprove,
  }) {
    return ChatSessionItem(
      id: id ?? this.id,
      title: title ?? this.title,
      module: module ?? this.module,
      updatedAt: updatedAt ?? this.updatedAt,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      score: score ?? this.score,
      messageCount: messageCount ?? this.messageCount,
      summary: summary ?? this.summary,
      strengths: strengths ?? this.strengths,
      areasToImprove: areasToImprove ?? this.areasToImprove,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'module': module.name,
      'updated_at': updatedAt.millisecondsSinceEpoch,
      'start_time': startTime?.millisecondsSinceEpoch,
      'end_time': endTime?.millisecondsSinceEpoch,
      'score': score,
      'message_count': messageCount,
      'summary': summary,
      'strengths': strengths != null ? jsonEncode(strengths) : null,
      'areas_to_improve': areasToImprove != null ? jsonEncode(areasToImprove) : null,
    };
  }

  factory ChatSessionItem.fromMap(Map<String, dynamic> map) {
    List<String>? parseList(dynamic raw) {
      if (raw == null) return null;
      if (raw is List) return raw.map((e) => e.toString()).toList();
      if (raw is String) {
        try {
          final decoded = jsonDecode(raw);
          if (decoded is List) return decoded.map((e) => e.toString()).toList();
        } catch (_) {}
      }
      return null;
    }

    PracticeModule parseModule(dynamic raw) {
      if (raw is PracticeModule) return raw;
      if (raw is String) {
        return PracticeModule.values.firstWhere(
          (m) => m.name == raw || m.toString() == raw,
          orElse: () => PracticeModule.mockInterview,
        );
      }
      return PracticeModule.mockInterview;
    }

    DateTime? parseDateTime(dynamic raw) {
      if (raw == null) return null;
      if (raw is int) return DateTime.fromMillisecondsSinceEpoch(raw);
      if (raw is String) {
        final parsedInt = int.tryParse(raw);
        if (parsedInt != null) return DateTime.fromMillisecondsSinceEpoch(parsedInt);
        return DateTime.tryParse(raw);
      }
      return null;
    }

    return ChatSessionItem(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      module: parseModule(map['module']),
      updatedAt: parseDateTime(map['updated_at'] ?? map['updatedAt']) ?? DateTime.now(),
      startTime: parseDateTime(map['start_time'] ?? map['startTime']),
      endTime: parseDateTime(map['end_time'] ?? map['endTime']),
      score: map['score'] as int?,
      messageCount: (map['message_count'] ?? map['messageCount']) as int?,
      summary: map['summary']?.toString(),
      strengths: parseList(map['strengths']),
      areasToImprove: parseList(map['areas_to_improve'] ?? map['areasToImprove']),
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory ChatSessionItem.fromJson(Map<String, dynamic> json) =>
      ChatSessionItem.fromMap(json);
}
