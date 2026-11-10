class ProfileModel {
  final String fullName;
  final String programme;
  final String enrollmentNo;
  final String semester;
  final String batch;
  final String rollNo;
  final String email;
  final String phoneNumber;

  const ProfileModel({
    this.fullName = 'Student User',
    this.programme = 'Not Specified',
    this.enrollmentNo = 'Not Set',
    this.semester = '-',
    this.batch = '-',
    this.rollNo = '-',
    this.email = '',
    this.phoneNumber = '',
  });

  static const ProfileModel defaultProfile = ProfileModel();

  String get initials {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'SU';
    final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'SU';
    if (parts.length == 1) {
      return parts[0].length >= 2
          ? parts[0].substring(0, 2).toUpperCase()
          : parts[0][0].toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  ProfileModel copyWith({
    String? fullName,
    String? programme,
    String? enrollmentNo,
    String? semester,
    String? batch,
    String? rollNo,
    String? email,
    String? phoneNumber,
  }) {
    return ProfileModel(
      fullName: fullName ?? this.fullName,
      programme: programme ?? this.programme,
      enrollmentNo: enrollmentNo ?? this.enrollmentNo,
      semester: semester ?? this.semester,
      batch: batch ?? this.batch,
      rollNo: rollNo ?? this.rollNo,
      email: email ?? this.email,
      phoneNumber: phoneNumber ?? this.phoneNumber,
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
      'email': email,
      'phone_number': phoneNumber,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory ProfileModel.fromMap(Map<String, dynamic> map) {
    final rawName = (map['full_name'] ?? map['fullName'] ?? '').toString();
    final rawProg = (map['programme'] ?? '').toString();
    final rawEn = (map['enrollment_no'] ?? map['enrollmentNo'] ?? '').toString();
    final rawSem = (map['semester'] ?? '').toString();
    final rawBatch = (map['batch'] ?? '').toString();
    final rawRoll = (map['roll_no'] ?? map['rollNo'] ?? '').toString();
    final rawEmail = (map['email'] ?? map['email_address'] ?? '').toString();
    final rawPhone =
        (map['phone_number'] ?? map['phoneNumber'] ?? map['phone'] ?? '').toString();

    // Sanitize any legacy personal data from previous seeds
    final isLegacyPersonalData = rawName.toLowerCase().contains('prashant') ||
        rawName.toLowerCase().contains('vala') ||
        rawEn == '24010101294' ||
        rawEmail.contains('darshan.ac.in') ||
        rawPhone.contains('98765');

    if (isLegacyPersonalData) {
      return const ProfileModel();
    }

    return ProfileModel(
      fullName: rawName.isNotEmpty ? rawName : 'Student User',
      programme: rawProg.isNotEmpty ? rawProg : 'Not Specified',
      enrollmentNo: rawEn.isNotEmpty ? rawEn : 'Not Set',
      semester: rawSem.isNotEmpty ? rawSem : '-',
      batch: rawBatch.isNotEmpty ? rawBatch : '-',
      rollNo: rawRoll.isNotEmpty ? rawRoll : '-',
      email: rawEmail,
      phoneNumber: rawPhone,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory ProfileModel.fromJson(Map<String, dynamic> json) =>
      ProfileModel.fromMap(json);
}
