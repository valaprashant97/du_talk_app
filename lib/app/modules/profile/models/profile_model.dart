class ProfileModel {
  final String fullName;
  final String programme;
  final String enrollmentNo;
  final String semester;
  final String batch;
  final String rollNo;

  const ProfileModel({
    required this.fullName,
    required this.programme,
    required this.enrollmentNo,
    required this.semester,
    required this.batch,
    required this.rollNo,
  });

  String get initials {
    final parts = fullName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return 'VP';
    if (parts.length == 1) return parts[0][0].toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  ProfileModel copyWith({
    String? fullName,
    String? programme,
    String? enrollmentNo,
    String? semester,
    String? batch,
    String? rollNo,
  }) {
    return ProfileModel(
      fullName: fullName ?? this.fullName,
      programme: programme ?? this.programme,
      enrollmentNo: enrollmentNo ?? this.enrollmentNo,
      semester: semester ?? this.semester,
      batch: batch ?? this.batch,
      rollNo: rollNo ?? this.rollNo,
    );
  }

  Map<String, dynamic> toMap({int id = 1}) {
    return {
      'id': id,
      'full_name': fullName,
      'programme': programme,
      'enrollment_no': enrollmentNo,
      'semester': semester,
      'batch': batch,
      'roll_no': rollNo,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory ProfileModel.fromMap(Map<String, dynamic> map) {
    return ProfileModel(
      fullName: (map['full_name'] ?? map['fullName'] ?? '').toString(),
      programme: (map['programme'] ?? '').toString(),
      enrollmentNo: (map['enrollment_no'] ?? map['enrollmentNo'] ?? '').toString(),
      semester: (map['semester'] ?? '').toString(),
      batch: (map['batch'] ?? '').toString(),
      rollNo: (map['roll_no'] ?? map['rollNo'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory ProfileModel.fromJson(Map<String, dynamic> json) =>
      ProfileModel.fromMap(json);
}
