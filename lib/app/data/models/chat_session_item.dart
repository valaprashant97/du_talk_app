import '../../core/utils/date_time_utils.dart';
import '../enums/practice_enums.dart';

class ChatSessionItem {
  final String id;
  final String title;
  final PracticeModule module;
  final DateTime updatedAt;
  final DateTime? startTime;
  final DateTime? endTime;

  const ChatSessionItem({
    required this.id,
    required this.title,
    required this.module,
    required this.updatedAt,
    this.startTime,
    this.endTime,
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

  ChatSessionItem copyWith({
    String? id,
    String? title,
    PracticeModule? module,
    DateTime? updatedAt,
    DateTime? startTime,
    DateTime? endTime,
  }) {
    return ChatSessionItem(
      id: id ?? this.id,
      title: title ?? this.title,
      module: module ?? this.module,
      updatedAt: updatedAt ?? this.updatedAt,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
    );
  }
}
