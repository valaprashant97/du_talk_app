import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/utils/profile_validator.dart';
import '../../../core/widgets/app_snackbar.dart';
import '../controllers/profile_controller.dart';
import '../models/profile_model.dart';

/// Unified glassmorphic Students Profile form dialog used for both mandatory
/// first-time onboarding ([isOnboarding] = true) and editing from Profile screen.
class FirstTimeProfileSetupDialog extends StatefulWidget {
  final bool isOnboarding;

  const FirstTimeProfileSetupDialog({
    super.key,
    this.isOnboarding = true,
  });

  @override
  State<FirstTimeProfileSetupDialog> createState() =>
      _FirstTimeProfileSetupDialogState();
}

class _FirstTimeProfileSetupDialogState
    extends State<FirstTimeProfileSetupDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _firstNameCtrl;
  late final TextEditingController _lastNameCtrl;
  late final TextEditingController _semesterCtrl;
  late final TextEditingController _programmeCtrl;
  late final TextEditingController _batchCtrl;
  late final TextEditingController _enrollmentCtrl;
  late final TextEditingController _rollCtrl;
  late final TextEditingController _emailCtrl;

  AutovalidateMode _autovalidateMode = AutovalidateMode.disabled;

  @override
  void initState() {
    super.initState();
    final current = ProfileController.to.profile.value;
    String nonPlaceholder(String value, List<String> placeholders) {
      final trimmed = value.trim();
      final lower = trimmed.toLowerCase();
      if (placeholders.any((p) => p.toLowerCase() == lower)) return '';
      return trimmed;
    }

    final isDefaultName =
        current.firstName.trim().toLowerCase() == 'student' &&
            current.lastName.trim().toLowerCase() == 'user';
    _firstNameCtrl = TextEditingController(
      text: isDefaultName ? '' : current.firstName.trim(),
    );
    _lastNameCtrl = TextEditingController(
      text: isDefaultName ? '' : current.lastName.trim(),
    );
    _semesterCtrl = TextEditingController(
      text: nonPlaceholder(current.semester, const ['-']),
    );
    _programmeCtrl = TextEditingController(
      text: nonPlaceholder(current.programme, const ['Not Specified']),
    );
    _batchCtrl = TextEditingController(
      text: nonPlaceholder(current.batch, const ['-']),
    );
    _enrollmentCtrl = TextEditingController(
      text: nonPlaceholder(current.enrollmentNo, const ['Not Set']),
    );
    _rollCtrl = TextEditingController(
      text: nonPlaceholder(current.rollNo, const ['-']),
    );
    _emailCtrl = TextEditingController(text: current.email.trim());

    if (!isDefaultName &&
        _firstNameCtrl.text.isNotEmpty &&
        _lastNameCtrl.text.isEmpty) {
      _autovalidateMode = AutovalidateMode.always;
    }
  }

  @override
  void dispose() {
    _firstNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _semesterCtrl.dispose();
    _programmeCtrl.dispose();
    _batchCtrl.dispose();
    _enrollmentCtrl.dispose();
    _rollCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_autovalidateMode != AutovalidateMode.onUserInteraction) {
      setState(() {
        _autovalidateMode = AutovalidateMode.onUserInteraction;
      });
    }
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final updated = ProfileModel(
      firstName: _firstNameCtrl.text.trim(),
      lastName: _lastNameCtrl.text.trim(),
      semester: _semesterCtrl.text.trim(),
      programme: _programmeCtrl.text.trim(),
      batch: _batchCtrl.text.trim(),
      enrollmentNo: _enrollmentCtrl.text.trim(),
      rollNo: _rollCtrl.text.trim(),
      email: _emailCtrl.text.trim(),
    );

    final saved = await ProfileController.to.saveInitialProfile(updated);
    if (saved && !widget.isOnboarding) {
      Get.back();
      AppSnackbar.show('Academic profile updated successfully.');
    }
  }

  Widget _buildField({
    required Key fieldKey,
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required String? Function(String?) validator,
    required bool isDark,
    required Color primaryTextColor,
    required Color secondaryTextColor,
    required Color borderColor,
    required Color inputFillColor,
    TextInputType keyboardType = TextInputType.text,
    TextInputAction textInputAction = TextInputAction.next,
    VoidCallback? onFieldSubmitted,
  }) {
    final accent = isDark ? AppColors.primaryLight : AppColors.primary;
    final mutedColor =
        isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted;

    return TextFormField(
      key: fieldKey,
      controller: controller,
      keyboardType: keyboardType,
      textInputAction: textInputAction,
      validator: validator,
      onFieldSubmitted: onFieldSubmitted != null ? (_) => onFieldSubmitted() : null,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        color: primaryTextColor,
      ),
      decoration: InputDecoration(
        labelText: '$label *',
        hintText: hint,
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: secondaryTextColor,
        ),
        hintStyle: TextStyle(
          fontSize: 13,
          color: mutedColor,
        ),
        prefixIcon: Icon(icon, size: 19, color: accent),
        filled: true,
        fillColor: inputFillColor,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: borderColor, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: BorderSide(color: accent, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: const BorderSide(color: AppColors.error, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
          borderSide: const BorderSide(color: AppColors.error, width: 1.5),
        ),
        errorMaxLines: 2,
      ),
    );
  }

  Widget _buildResponsiveRow({
    required bool stackSingleColumn,
    required Widget first,
    required Widget second,
  }) {
    if (stackSingleColumn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          first,
          const SizedBox(height: 16),
          second,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const SizedBox(width: 16),
        Expanded(child: second),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark(context);
    final borderColor = isDark
        ? Colors.white.withValues(alpha: 0.14)
        : AppColors.lightBorder.withValues(alpha: 0.85);
    final glassSurfaceColor = isDark
        ? AppColors.darkSurface.withValues(alpha: 0.84)
        : AppColors.lightSurface.withValues(alpha: 0.90);
    final inputFillColor = isDark
        ? AppColors.darkCard.withValues(alpha: 0.72)
        : AppColors.lightCard.withValues(alpha: 0.80);
    final primaryTextColor =
        isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final secondaryTextColor =
        isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final buttonBg = isDark
        ? AppColors.darkActiveItemBg
        : AppColors.lightActiveItemBg;
    final buttonFg = isDark
        ? AppColors.darkTextPrimary
        : AppColors.lightTextPrimary;

    return PopScope(
      canPop: !widget.isOnboarding,
      child: CallbackShortcuts(
        bindings: widget.isOnboarding
            ? {
                // Swallow Escape so desktop users cannot dismiss mandatory onboarding.
                const SingleActivator(LogicalKeyboardKey.escape): () {},
              }
            : const {},
        child: FocusScope(
          autofocus: true,
          child: Material(
            key: const Key('first_time_profile_setup_dialog'),
            type: MaterialType.transparency,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Dark semi-transparent backdrop + subtle blur over underlying app
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.isOnboarding ? null : () => Get.back(),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                    child: Container(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.62)
                          : Colors.black.withValues(alpha: 0.42),
                    ),
                  ),
                ),

                // Centered Frosted Glass Card
                SafeArea(
                  child: Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSpacing.xl),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 680),
                        child: ClipRRect(
                          borderRadius:
                              BorderRadius.circular(AppSpacing.radiusMd),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                            child: Container(
                              decoration: BoxDecoration(
                                color: glassSurfaceColor,
                                borderRadius:
                                    BorderRadius.circular(AppSpacing.radiusMd),
                                border: Border.all(color: borderColor, width: 1),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withValues(
                                      alpha: isDark ? 0.45 : 0.14,
                                    ),
                                    blurRadius: 32,
                                    offset: const Offset(0, 12),
                                  ),
                                ],
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // Header
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      24,
                                      24,
                                      24,
                                      18,
                                    ),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Students Profile',
                                                style: TextStyle(
                                                  fontSize: 20,
                                                  fontWeight: FontWeight.w700,
                                                  color: primaryTextColor,
                                                ),
                                              ),
                                              const SizedBox(height: 4),
                                              Text(
                                                'Please enter your academic information',
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  height: 1.4,
                                                  color: secondaryTextColor,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (!widget.isOnboarding)
                                          IconButton(
                                            key: const Key(
                                              'close_profile_edit_button',
                                            ),
                                            icon: Icon(
                                              Icons.close_rounded,
                                              color: secondaryTextColor,
                                              size: 20,
                                            ),
                                            tooltip: 'Close',
                                            onPressed: () => Get.back(),
                                          ),
                                      ],
                                    ),
                                  ),

                          Divider(height: 1, thickness: 1, color: borderColor),

                          // Form Body
                          LayoutBuilder(
                            builder: (context, constraints) {
                              final stackSingleColumn =
                                  constraints.maxWidth < 600;

                              return Padding(
                                padding: const EdgeInsets.all(24),
                                child: Form(
                                  key: _formKey,
                                  autovalidateMode: _autovalidateMode,
                                  child: Column(
                                    children: [
                                      // Row 1: First Name | Last Name
                                      _buildResponsiveRow(
                                        stackSingleColumn: stackSingleColumn,
                                        first: _buildField(
                                          fieldKey: const Key(
                                            'setup_first_name_field',
                                          ),
                                          controller: _firstNameCtrl,
                                          label: 'First Name',
                                          hint: 'Enter your first name',
                                          icon: Icons.person_outline_rounded,
                                          validator: ProfileValidator
                                              .validateFirstName,
                                          isDark: isDark,
                                          primaryTextColor: primaryTextColor,
                                          secondaryTextColor:
                                              secondaryTextColor,
                                          borderColor: borderColor,
                                          inputFillColor: inputFillColor,
                                        ),
                                        second: _buildField(
                                          fieldKey: const Key(
                                            'setup_last_name_field',
                                          ),
                                          controller: _lastNameCtrl,
                                          label: 'Last Name',
                                          hint: 'Enter your last name',
                                          icon: Icons.person_outline_rounded,
                                          validator:
                                              ProfileValidator.validateLastName,
                                          isDark: isDark,
                                          primaryTextColor: primaryTextColor,
                                          secondaryTextColor:
                                              secondaryTextColor,
                                          borderColor: borderColor,
                                          inputFillColor: inputFillColor,
                                        ),
                                      ),
                                      const SizedBox(height: 16),

                                      // Row 2: Programme | Semester
                                      _buildResponsiveRow(
                                        stackSingleColumn: stackSingleColumn,
                                        first: _buildField(
                                          fieldKey: const Key(
                                            'setup_programme_field',
                                          ),
                                          controller: _programmeCtrl,
                                          label: 'Programme',
                                          hint: 'e.g. B.Tech (CSE)',
                                          icon: Icons.school_outlined,
                                          validator: ProfileValidator
                                              .validateProgramme,
                                          isDark: isDark,
                                          primaryTextColor: primaryTextColor,
                                          secondaryTextColor:
                                              secondaryTextColor,
                                          borderColor: borderColor,
                                          inputFillColor: inputFillColor,
                                        ),
                                        second: _buildField(
                                          fieldKey: const Key(
                                            'setup_semester_field',
                                          ),
                                          controller: _semesterCtrl,
                                          label: 'Semester',
                                          hint: 'e.g. 6',
                                          icon: Icons.auto_stories_outlined,
                                          validator:
                                              ProfileValidator.validateSemester,
                                          isDark: isDark,
                                          primaryTextColor: primaryTextColor,
                                          secondaryTextColor:
                                              secondaryTextColor,
                                          borderColor: borderColor,
                                          inputFillColor: inputFillColor,
                                        ),
                                      ),
                                      const SizedBox(height: 16),

                                      // Row 3: Batch | Enrollment Number
                                      _buildResponsiveRow(
                                        stackSingleColumn: stackSingleColumn,
                                        first: _buildField(
                                          fieldKey: const Key(
                                            'setup_batch_field',
                                          ),
                                          controller: _batchCtrl,
                                          label: 'Batch',
                                          hint: 'e.g. A1, A2, B3, C4',
                                          icon: Icons.group_work_outlined,
                                          validator:
                                              ProfileValidator.validateBatch,
                                          isDark: isDark,
                                          primaryTextColor: primaryTextColor,
                                          secondaryTextColor:
                                              secondaryTextColor,
                                          borderColor: borderColor,
                                          inputFillColor: inputFillColor,
                                        ),
                                        second: _buildField(
                                          fieldKey: const Key(
                                            'setup_enrollment_field',
                                          ),
                                          controller: _enrollmentCtrl,
                                          label: 'Enrollment Number',
                                          hint: 'Enter enrollment number',
                                          icon: Icons.badge_outlined,
                                          validator: ProfileValidator
                                              .validateEnrollmentNo,
                                          isDark: isDark,
                                          primaryTextColor: primaryTextColor,
                                          secondaryTextColor:
                                              secondaryTextColor,
                                          borderColor: borderColor,
                                          inputFillColor: inputFillColor,
                                        ),
                                      ),
                                      const SizedBox(height: 16),

                                      // Row 4: Roll Number | Email Address
                                      _buildResponsiveRow(
                                        stackSingleColumn: stackSingleColumn,
                                        first: _buildField(
                                          fieldKey: const Key(
                                            'setup_roll_field',
                                          ),
                                          controller: _rollCtrl,
                                          label: 'Roll Number',
                                          hint: 'Enter roll number',
                                          icon:
                                              Icons.format_list_numbered_rounded,
                                          validator:
                                              ProfileValidator.validateRollNo,
                                          isDark: isDark,
                                          primaryTextColor: primaryTextColor,
                                          secondaryTextColor:
                                              secondaryTextColor,
                                          borderColor: borderColor,
                                          inputFillColor: inputFillColor,
                                        ),
                                        second: _buildField(
                                          fieldKey: const Key(
                                            'setup_email_field',
                                          ),
                                          controller: _emailCtrl,
                                          label: 'Email Address',
                                          hint: 'student@university.edu',
                                          icon: Icons.mail_outline_rounded,
                                          keyboardType:
                                              TextInputType.emailAddress,
                                          textInputAction: TextInputAction.done,
                                          onFieldSubmitted: _submit,
                                          validator:
                                              ProfileValidator.validateEmail,
                                          isDark: isDark,
                                          primaryTextColor: primaryTextColor,
                                          secondaryTextColor:
                                              secondaryTextColor,
                                          borderColor: borderColor,
                                          inputFillColor: inputFillColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),

                          Divider(height: 1, thickness: 1, color: borderColor),

                          // Footer Action Bar
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 24,
                              vertical: 16,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: Text(
                                    '* All fields are mandatory',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w500,
                                      color: secondaryTextColor,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (!widget.isOnboarding) ...[
                                      OutlinedButton(
                                        key: const Key(
                                          'cancel_profile_edit_button',
                                        ),
                                        onPressed: () => Get.back(),
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: secondaryTextColor,
                                          side: BorderSide(
                                            color: borderColor,
                                            width: 1,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 13,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              AppSpacing.radiusSm,
                                            ),
                                          ),
                                        ),
                                        child: const Text(
                                          'Cancel',
                                          style: TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                    ],
                                    Obx(() {
                                      final saving = ProfileController
                                          .to.isSavingInitialProfile.value;
                                      return ElevatedButton.icon(
                                        key: const Key(
                                          'save_and_continue_button',
                                        ),
                                        onPressed: saving ? null : _submit,
                                        icon: saving
                                            ? SizedBox(
                                                width: 16,
                                                height: 16,
                                                child:
                                                    CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: buttonFg,
                                                ),
                                              )
                                            : Icon(
                                                widget.isOnboarding
                                                    ? Icons
                                                        .arrow_forward_rounded
                                                    : Icons.check_rounded,
                                                size: 18,
                                              ),
                                        label: Text(
                                          saving
                                              ? 'Saving...'
                                              : (widget.isOnboarding
                                                  ? 'Save & Continue'
                                                  : 'Save Changes'),
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: buttonBg,
                                          foregroundColor: buttonFg,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 22,
                                            vertical: 13,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              AppSpacing.radiusSm,
                                            ),
                                            side: BorderSide(
                                              color: isDark
                                                  ? AppColors.darkBorder
                                                  : AppColors
                                                      .lightBorderSelected
                                                      .withValues(alpha: 0.35),
                                            ),
                                          ),
                                          elevation: 0,
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  ),
),
),
),
);
}
}
