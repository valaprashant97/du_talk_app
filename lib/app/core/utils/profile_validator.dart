import '../../data/models/profile_model.dart';

/// Validation rules and utilities for student profile fields.
class ProfileValidator {
  ProfileValidator._();

  /// Validates Full Name (Required, minimum 2 characters).
  static String? validateFullName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Full Name is required.';
    }
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      return 'Please enter a valid full name (at least 2 characters).';
    }
    return null;
  }

  /// Validates Email Address (Required, standard email format).
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email Address is required.';
    }
    final trimmed = value.trim();
    // Standard RFC-compliant email regex pattern
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$',
    );
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address (e.g. student@example.com).';
    }
    return null;
  }

  /// Validates Phone Number (7-15 digits with optional leading +).
  /// When [required] is true, blank input returns an error message.
  static String? validatePhoneNumber(String? value, {bool required = false}) {
    if (value == null || value.trim().isEmpty) {
      return required ? 'Phone Number is required.' : null;
    }
    final trimmed = value.trim();
    final digitsOnly = trimmed.replaceAll(RegExp(r'[\s\-\(\)\.]'), '');
    final phoneRegex = RegExp(r'^\+?[0-9]{7,15}$');
    if (!phoneRegex.hasMatch(digitsOnly)) {
      return required
          ? 'Please enter a valid phone number (7–15 digits).'
          : 'Please enter a valid phone number (7–15 digits) or leave blank.';
    }
    return null;
  }

  /// Validates Programme / Course (Required).
  static String? validateProgramme(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Programme / Course is required.';
    }
    return null;
  }

  /// Validates Semester (Required).
  static String? validateSemester(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Semester is required.';
    }
    return null;
  }

  /// Validates Batch (Required).
  static String? validateBatch(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Batch is required.';
    }
    return null;
  }

  /// Validates Enrollment Number (Required).
  static String? validateEnrollmentNo(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enrollment Number is required.';
    }
    return null;
  }

  /// Validates Roll Number (Required).
  static String? validateRollNo(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Roll Number is required.';
    }
    return null;
  }

  /// Returns true only when all 8 required student profile fields contain real,
  /// non-placeholder, valid values.
  static bool isProfileComplete(ProfileModel profile) {
    final name = profile.fullName.trim();
    final prog = profile.programme.trim();
    final sem = profile.semester.trim();
    final batch = profile.batch.trim();
    final en = profile.enrollmentNo.trim();
    final roll = profile.rollNo.trim();

    if (name.toLowerCase() == 'student user') return false;
    if (prog.toLowerCase() == 'not specified') return false;
    if (en.toLowerCase() == 'not set') return false;
    if (sem == '-' || batch == '-' || roll == '-') return false;

    return validateFullName(name) == null &&
        validateSemester(sem) == null &&
        validateProgramme(prog) == null &&
        validateBatch(batch) == null &&
        validateEnrollmentNo(en) == null &&
        validateRollNo(roll) == null &&
        validateEmail(profile.email) == null &&
        validatePhoneNumber(profile.phoneNumber, required: true) == null;
  }

  /// Computes student initials from Full Name.
  /// First letter of first word and first letter of last word.
  /// Handles single names, extra spaces, and empty strings gracefully.
  static String getInitials(String? fullName) {
    if (fullName == null) return 'SU';
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return 'SU';

    final parts =
        trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'SU';

    if (parts.length == 1) {
      final single = parts.first;
      return single.length >= 2
          ? single.substring(0, 2).toUpperCase()
          : single[0].toUpperCase();
    }

    final first = parts.first[0].toUpperCase();
    final last = parts.last[0].toUpperCase();
    return '$first$last';
  }
}
