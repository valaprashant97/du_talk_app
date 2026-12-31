class ProfileModel {
  final String firstName;
  final String lastName;
  final String programme;
  final String enrollmentNo;
  final String semester;
  final String batch;
  final String rollNo;
  final String email;

  const ProfileModel({
    this.firstName = 'Student',
    this.lastName = 'User',
    this.programme = 'Not Specified',
    this.enrollmentNo = 'Not Set',
    this.semester = '-',
    this.batch = '-',
    this.rollNo = '-',
    this.email = '',
  });

  static const ProfileModel defaultProfile = ProfileModel();

  /// Combined display name formatted as "First Last".
  String get fullName {
    final first = firstName.trim();
    final last = lastName.trim();
    if (first.isEmpty && last.isEmpty) return 'Student User';
    if (last.isEmpty) return first;
    if (first.isEmpty) return last;
    return '$first $last';
  }

  /// Splits a legacy full name string at the first whitespace boundary.
  /// If there is only one word, [lastName] is left empty.
  static ({String firstName, String lastName}) splitFullName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      return (firstName: '', lastName: '');
    }
    final match = RegExp(r'\s+').firstMatch(trimmed);
    if (match == null) {
      return (firstName: trimmed, lastName: '');
    }
    final first = trimmed.substring(0, match.start).trim();
    final rest = trimmed.substring(match.end).trim();
    return (firstName: first, lastName: rest);
  }

  String get initials {
    final first = firstName.trim();
    final last = lastName.trim();
    if (first.isNotEmpty && last.isNotEmpty) {
      return '${first[0]}${last[0]}'.toUpperCase();
    }
    final source = first.isNotEmpty ? first : last;
    if (source.isEmpty) return 'SU';
    return source.length >= 2
        ? source.substring(0, 2).toUpperCase()
        : source[0].toUpperCase();
  }

  ProfileModel copyWith({
    String? firstName,
    String? lastName,
    String? programme,
    String? enrollmentNo,
    String? semester,
    String? batch,
    String? rollNo,
    String? email,
  }) {
    return ProfileModel(
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      programme: programme ?? this.programme,
      enrollmentNo: enrollmentNo ?? this.enrollmentNo,
      semester: semester ?? this.semester,
      batch: batch ?? this.batch,
      rollNo: rollNo ?? this.rollNo,
      email: email ?? this.email,
    );
  }

  Map<String, dynamic> toMap({int id = 1}) {
    return {
      'id': id,
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'programme': programme,
      'enrollment_no': enrollmentNo,
      'semester': semester,
      'batch': batch,
      'roll_no': rollNo,
      'email': email,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    };
  }

  factory ProfileModel.fromMap(Map<String, dynamic> map) {
    String firstName;
    String lastName;

    if (map.containsKey('first_name') || map.containsKey('firstName')) {
      firstName = (map['first_name'] ?? map['firstName'] ?? '').toString().trim();
      lastName = (map['last_name'] ?? map['lastName'] ?? '').toString().trim();
    } else {
      final legacyFullName =
          (map['full_name'] ?? map['fullName'] ?? '').toString();
      final parts = splitFullName(legacyFullName);
      firstName = parts.firstName;
      lastName = parts.lastName;
    }

    final rawProg = (map['programme'] ?? '').toString();
    final rawEn = (map['enrollment_no'] ?? map['enrollmentNo'] ?? '').toString();
    final rawSem = (map['semester'] ?? '').toString();
    final rawBatch = (map['batch'] ?? '').toString();
    final rawRoll = (map['roll_no'] ?? map['rollNo'] ?? '').toString();
    final rawEmail = (map['email'] ?? map['email_address'] ?? '').toString();

    return ProfileModel(
      firstName: firstName,
      lastName: lastName,
      programme: rawProg.isNotEmpty ? rawProg : 'Not Specified',
      enrollmentNo: rawEn.isNotEmpty ? rawEn : 'Not Set',
      semester: rawSem.isNotEmpty ? rawSem : '-',
      batch: rawBatch.isNotEmpty ? rawBatch : '-',
      rollNo: rawRoll.isNotEmpty ? rawRoll : '-',
      email: rawEmail,
    );
  }

  Map<String, dynamic> toJson() => toMap();

  factory ProfileModel.fromJson(Map<String, dynamic> json) =>
      ProfileModel.fromMap(json);
}
