class TranscriptMessage {
  final String id;
  final bool isAi;
  final String senderName;
  final String text;
  final String timestamp;

  const TranscriptMessage({
    required this.id,
    required this.isAi,
    required this.senderName,
    required this.text,
    required this.timestamp,
  });

  TranscriptMessage copyWith({
    String? id,
    bool? isAi,
    String? senderName,
    String? text,
    String? timestamp,
  }) {
    return TranscriptMessage(
      id: id ?? this.id,
      isAi: isAi ?? this.isAi,
      senderName: senderName ?? this.senderName,
      text: text ?? this.text,
      timestamp: timestamp ?? this.timestamp,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'isAi': isAi,
      'senderName': senderName,
      'text': text,
      'timestamp': timestamp,
    };
  }

  factory TranscriptMessage.fromJson(Map<String, dynamic> json) {
    return TranscriptMessage(
      id: json['id'] as String? ?? '',
      isAi: json['isAi'] as bool? ?? false,
      senderName: json['senderName'] as String? ?? '',
      text: json['text'] as String? ?? '',
      timestamp: json['timestamp'] as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is TranscriptMessage &&
        other.id == id &&
        other.isAi == isAi &&
        other.senderName == senderName &&
        other.text == text &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode => Object.hash(id, isAi, senderName, text, timestamp);

  @override
  String toString() {
    return 'TranscriptMessage(id: $id, isAi: $isAi, senderName: $senderName, text: $text, timestamp: $timestamp)';
  }
}
