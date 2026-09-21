import '../controllers/session_controller.dart';

/// Represents a practice chat session item shown in the desktop sidebar.
class ChatSessionItem {
  final String id;
  final String title;
  final PracticeModule module;
  final DateTime updatedAt;

  const ChatSessionItem({
    required this.id,
    required this.title,
    required this.module,
    required this.updatedAt,
  });

  String get timeFormatted {
    final now = DateTime.now();
    final diff = now.difference(updatedAt);

    if (diff.inMinutes < 1) {
      return 'Just now';
    } else if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m ago';
    } else if (diff.inHours < 24 && now.day == updatedAt.day) {
      final hour = updatedAt.hour == 0
          ? 12
          : (updatedAt.hour > 12 ? updatedAt.hour - 12 : updatedAt.hour);
      final minute = updatedAt.minute.toString().padLeft(2, '0');
      final period = updatedAt.hour >= 12 ? 'PM' : 'AM';
      return '$hour:$minute $period';
    } else if (diff.inDays == 1 || (diff.inHours < 48 && now.day - updatedAt.day == 1)) {
      return 'Yesterday';
    } else {
      const months = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      final month = months[updatedAt.month - 1];
      return '$month ${updatedAt.day}';
    }
  }

  ChatSessionItem copyWith({
    String? id,
    String? title,
    PracticeModule? module,
    DateTime? updatedAt,
  }) {
    return ChatSessionItem(
      id: id ?? this.id,
      title: title ?? this.title,
      module: module ?? this.module,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
