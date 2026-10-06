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
}
