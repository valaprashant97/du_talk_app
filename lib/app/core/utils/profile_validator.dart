import '../../data/models/profile_model.dart';

/// Validation rules and utilities for student profile fields.
class ProfileValidator {
  ProfileValidator._();

  /// Validates First Name (Required, no empty or whitespace-only values).
  static String? validateFirstName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'First Name is required.';
    }
    return null;
  }

  /// Validates Last Name (Required, no empty or whitespace-only values).
  static String? validateLastName(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Last Name is required.';
    }
    return null;
  }

  /// Validates Email Address (Required, standard email format).
  static String? validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Email Address is required.';
    }
    final trimmed = value.trim();
    final emailRegex = RegExp(
      r'^[a-zA-Z0-9.!#$%&’*+/=?^_`{|}~-]+@[a-zA-Z0-9-]+(?:\.[a-zA-Z0-9-]+)+$',
    );
    if (!emailRegex.hasMatch(trimmed)) {
      return 'Please enter a valid email address (e.g. student@example.com).';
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
    final first = profile.firstName.trim();
    final last = profile.lastName.trim();
    final prog = profile.programme.trim();
    final sem = profile.semester.trim();
    final batch = profile.batch.trim();
    final en = profile.enrollmentNo.trim();
    final roll = profile.rollNo.trim();

    if (first.toLowerCase() == 'student' && last.toLowerCase() == 'user') {
      return false;
    }
    if (prog.toLowerCase() == 'not specified') return false;
    if (en.toLowerCase() == 'not set') return false;
    if (sem == '-' || batch == '-' || roll == '-') return false;

    return validateFirstName(first) == null &&
        validateLastName(last) == null &&
        validateSemester(sem) == null &&
        validateProgramme(prog) == null &&
        validateBatch(batch) == null &&
        validateEnrollmentNo(en) == null &&
        validateRollNo(roll) == null &&
        validateEmail(profile.email) == null;
  }

  /// Computes student initials from First and Last Name.
  static String getInitials(String? fullName) {
    if (fullName == null) return 'SU';
    final parts = ProfileModel.splitFullName(fullName);
    return ProfileModel(
      firstName: parts.firstName,
      lastName: parts.lastName,
    ).initials;
  }
}
