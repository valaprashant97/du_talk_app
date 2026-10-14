import 'package:flutter/material.dart';
import '../../../core/colors/app_colors.dart';
import '../../../core/constants/app_spacing.dart';
import '../../../core/typography/app_typography.dart';

class DesktopDropdownField<T> extends StatefulWidget {
  final String label;
  final String? subtitle;
  final IconData leadingIcon;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  const DesktopDropdownField({
    super.key,
    required this.label,
    this.subtitle,
    required this.leadingIcon,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  @override
  State<DesktopDropdownField<T>> createState() => _DesktopDropdownFieldState<T>();
}

class _DesktopDropdownFieldState<T> extends State<DesktopDropdownField<T>> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bgColor = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final borderColor = _isHovered
        ? (isDark ? AppColors.darkBorderHover : AppColors.lightBorderHover)
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final labelColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;
    final iconColor = _isHovered
        ? (isDark ? AppColors.darkTextPrimary : AppColors.primary)
        : labelColor;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              widget.label,
              style: AppTypography.settingLabel.copyWith(
                color: labelColor,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            if (widget.subtitle != null)
              Text(
                widget.subtitle!,
                style: AppTypography.cardSubtitle.copyWith(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        AppSpacing.h8,
        MouseRegion(
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 44,
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(color: borderColor, width: _isHovered ? 1.5 : 1),
              boxShadow: _isHovered
                  ? [
                      BoxShadow(
                        color: (isDark ? Colors.black : AppColors.primary).withValues(alpha: isDark ? 0.25 : 0.06),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      )
                    ]
                  : null,
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: widget.value,
                isExpanded: true,
                dropdownColor: isDark ? AppColors.darkSurface : AppColors.lightSurface,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                icon: Icon(
                  Icons.keyboard_arrow_down_rounded,
                  size: 20,
                  color: iconColor,
                ),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: textColor,
                  fontFamily: AppTypography.fontFamily,
                ),
                items: widget.items,
                onChanged: widget.onChanged,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class SearchableCourseSelector extends StatefulWidget {
  final String label;
  final String selectedCourse;
  final List<String> courses;
  final ValueChanged<String> onSelected;

  const SearchableCourseSelector({
    super.key,
    required this.label,
    required this.selectedCourse,
    required this.courses,
    required this.onSelected,
  });

  @override
  State<SearchableCourseSelector> createState() => _SearchableCourseSelectorState();
}

class _SearchableCourseSelectorState extends State<SearchableCourseSelector> {
  bool _isHovered = false;

  void _showSearchDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => _CourseSearchDialog(
        courses: widget.courses,
        initialSelected: widget.selectedCourse,
        onSelected: (val) {
          widget.onSelected(val);
          Navigator.of(ctx).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bgColor = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final borderColor = _isHovered
        ? (isDark ? AppColors.darkBorderHover : AppColors.lightBorderHover)
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final labelColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: AppTypography.settingLabel.copyWith(
            color: labelColor,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        AppSpacing.h8,
        MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: GestureDetector(
            onTap: () => _showSearchDialog(context),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 44,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                border: Border.all(color: borderColor, width: _isHovered ? 1.5 : 1),
                boxShadow: _isHovered
                    ? [
                        BoxShadow(
                          color: (isDark ? Colors.black : AppColors.primary).withValues(alpha: isDark ? 0.25 : 0.06),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        )
                      ]
                    : null,
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.school_rounded,
                    size: 18,
                    color: _isHovered ? (isDark ? AppColors.darkTextPrimary : AppColors.primary) : labelColor,
                  ),
                  AppSpacing.w12,
                  Expanded(
                    child: Text(
                      widget.selectedCourse,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                        color: textColor,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: labelColor,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CourseSearchDialog extends StatefulWidget {
  final List<String> courses;
  final String initialSelected;
  final ValueChanged<String> onSelected;

  const _CourseSearchDialog({
    required this.courses,
    required this.initialSelected,
    required this.onSelected,
  });

  @override
  State<_CourseSearchDialog> createState() => _CourseSearchDialogState();
}

class _CourseSearchDialogState extends State<_CourseSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  late List<String> _filteredCourses;

  @override
  void initState() {
    super.initState();
    _filteredCourses = widget.courses;
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase().trim();
    setState(() {
      if (query.isEmpty) {
        _filteredCourses = widget.courses;
      } else {
        _filteredCourses = widget.courses
            .where((c) => c.toLowerCase().contains(query))
            .toList();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? AppColors.darkSurface : AppColors.lightSurface;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    return Dialog(
      backgroundColor: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
        side: BorderSide(color: borderColor),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480, maxHeight: 520),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Select Education / Course',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: textColor,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 20),
                    onPressed: () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                ],
              ),
              AppSpacing.h16,
              TextField(
                controller: _searchController,
                autofocus: true,
                style: TextStyle(fontSize: 13.5, color: textColor),
                decoration: InputDecoration(
                  hintText: 'Search course or degree...',
                  hintStyle: TextStyle(
                    fontSize: 13,
                    color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  ),
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  filled: true,
                  fillColor: isDark ? AppColors.darkCard : AppColors.lightBackground,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    borderSide: BorderSide(color: borderColor),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                    borderSide: BorderSide(
                      color: isDark ? AppColors.darkBorderSelected : AppColors.lightBorderSelected,
                      width: 1.5,
                    ),
                  ),
                ),
              ),
              AppSpacing.h16,
              Expanded(
                child: _filteredCourses.isEmpty
                    ? Center(
                        child: Text(
                          'No courses found',
                          style: TextStyle(
                            color: isDark
                                ? AppColors.darkTextSecondary
                                : AppColors.lightTextSecondary,
                            fontSize: 13,
                          ),
                        ),
                      )
                    : ListView.builder(
                        itemCount: _filteredCourses.length,
                        itemBuilder: (context, index) {
                          final course = _filteredCourses[index];
                          final isSelected = course == widget.initialSelected;
                          final accentColor =
                              isDark ? AppColors.darkBorderSelected : AppColors.lightBorderSelected;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: ListTile(
                              dense: true,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
                                side: isSelected
                                    ? BorderSide(color: accentColor, width: 1)
                                    : BorderSide.none,
                              ),
                              tileColor: isSelected
                                  ? (isDark
                                      ? AppColors.darkActiveItemBg
                                      : AppColors.lightActiveItemBg)
                                  : Colors.transparent,
                              leading: Icon(
                                Icons.school_rounded,
                                size: 18,
                                color: isSelected
                                    ? accentColor
                                    : (isDark
                                        ? AppColors.darkTextSecondary
                                        : AppColors.lightTextSecondary),
                              ),
                              title: Text(
                                course,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight:
                                      isSelected ? FontWeight.w600 : FontWeight.w500,
                                  color: isSelected ? accentColor : textColor,
                                ),
                              ),
                              trailing: isSelected
                                  ? Icon(
                                      Icons.check_circle_rounded,
                                      size: 18,
                                      color: accentColor,
                                    )
                                  : null,
                              onTap: () => widget.onSelected(course),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class PillSegmentSelector<T> extends StatelessWidget {
  final String label;
  final T selectedValue;
  final List<PillOption<T>> options;
  final ValueChanged<T> onSelected;

  const PillSegmentSelector({
    super.key,
    required this.label,
    required this.selectedValue,
    required this.options,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final containerBg = isDark ? AppColors.darkCard : AppColors.lightCard;
    final borderColor = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final labelColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.settingLabel.copyWith(
            color: labelColor,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        AppSpacing.h8,
        Container(
          height: 44,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: containerBg,
            borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: options.map((opt) {
              final isSelected = opt.value == selectedValue;

              return Expanded(
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => onSelected(opt.value),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeInOut,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? (isDark ? AppColors.darkActiveItemBg : AppColors.primary)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
                        border: isSelected
                            ? Border.all(
                                color: isDark
                                    ? AppColors.darkBorderSelected.withValues(alpha: 0.5)
                                    : AppColors.lightBorderSelected.withValues(alpha: 0.3),
                              )
                            : null,
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: isDark
                                      ? Colors.black.withValues(alpha: 0.3)
                                      : AppColors.primary.withValues(alpha: 0.2),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                )
                              ]
                            : null,
                      ),
                      alignment: Alignment.center,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (opt.icon != null) ...[
                            Icon(
                              opt.icon,
                              size: 14,
                              color: isSelected
                                  ? (isDark ? AppColors.darkTextPrimary : Colors.white)
                                  : (isDark
                                      ? AppColors.darkTextSecondary
                                      : AppColors.lightTextSecondary),
                            ),
                            const SizedBox(width: 4),
                          ],
                          Flexible(
                            child: Text(
                              opt.label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight:
                                    isSelected ? FontWeight.w600 : FontWeight.w500,
                                color: isSelected
                                    ? (isDark ? AppColors.darkTextPrimary : Colors.white)
                                    : (isDark
                                        ? AppColors.darkTextPrimary
                                        : AppColors.lightTextPrimary),
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class PillOption<T> {
  final T value;
  final String label;
  final IconData? icon;

  const PillOption({
    required this.value,
    required this.label,
    this.icon,
  });
}

class FilterChipGroup extends StatelessWidget {
  final String label;
  final String? subtitle;
  final List<String> options;
  final Set<String> selectedOptions;
  final ValueChanged<String> onToggle;

  const FilterChipGroup({
    super.key,
    required this.label,
    this.subtitle,
    required this.options,
    required this.selectedOptions,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final labelColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              label,
              style: AppTypography.settingLabel.copyWith(
                color: labelColor,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            if (subtitle != null)
              Text(
                subtitle!,
                style: AppTypography.cardSubtitle.copyWith(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        AppSpacing.h8,
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options.map((opt) {
            final isSelected = selectedOptions.contains(opt);

            return _SelectableChip(
              label: opt,
              isSelected: isSelected,
              onTap: () => onToggle(opt),
            );
          }).toList(),
        ),
      ],
    );
  }
}

class _SelectableChip extends StatefulWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _SelectableChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  State<_SelectableChip> createState() => _SelectableChipState();
}

class _SelectableChipState extends State<_SelectableChip> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final unselectedBg = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final unselectedBorder = isDark ? AppColors.darkBorder : AppColors.lightBorder;
    final unselectedText = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;

    final bgColor = widget.isSelected
        ? (isDark ? AppColors.darkActiveItemBg : AppColors.primary)
        : (_isHovered
            ? (isDark ? AppColors.darkHover : AppColors.lightHover)
            : unselectedBg);

    final borderColor = widget.isSelected
        ? (isDark ? AppColors.darkBorderSelected : AppColors.lightBorderSelected)
        : (_isHovered
            ? (isDark ? AppColors.darkBorderHover : AppColors.lightBorderHover)
            : unselectedBorder);

    final textColor = widget.isSelected
        ? (isDark ? AppColors.darkTextPrimary : Colors.white)
        : unselectedText;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.circular(AppSpacing.radiusXs),
            border: Border.all(
              color: borderColor,
              width: widget.isSelected ? 1.5 : 1,
            ),
            boxShadow: widget.isSelected
                ? [
                    BoxShadow(
                      color: isDark
                          ? Colors.black.withValues(alpha: 0.25)
                          : AppColors.primary.withValues(alpha: 0.12),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    )
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.isSelected) ...[
                Icon(
                  Icons.check_rounded,
                  size: 14,
                  color: isDark ? AppColors.darkTextPrimary : Colors.white,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: widget.isSelected ? FontWeight.w600 : FontWeight.w500,
                  color: textColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DesktopTextField extends StatefulWidget {
  final String label;
  final String? subtitle;
  final String hintText;
  final IconData leadingIcon;
  final TextEditingController controller;
  final ValueChanged<String>? onChanged;

  const DesktopTextField({
    super.key,
    required this.label,
    this.subtitle,
    required this.hintText,
    required this.leadingIcon,
    required this.controller,
    this.onChanged,
  });

  @override
  State<DesktopTextField> createState() => _DesktopTextFieldState();
}

class _DesktopTextFieldState extends State<DesktopTextField> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final bgColor = isDark ? AppColors.darkCard : AppColors.lightSurface;
    final borderColor = _isHovered
        ? (isDark ? AppColors.darkBorderHover : AppColors.lightBorderHover)
        : (isDark ? AppColors.darkBorder : AppColors.lightBorder);
    final textColor = isDark ? AppColors.darkTextPrimary : AppColors.lightTextPrimary;
    final labelColor = isDark ? AppColors.darkTextSecondary : AppColors.lightTextSecondary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              widget.label,
              style: AppTypography.settingLabel.copyWith(
                color: labelColor,
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
            if (widget.subtitle != null)
              Text(
                widget.subtitle!,
                style: AppTypography.cardSubtitle.copyWith(
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                  fontSize: 11,
                ),
              ),
          ],
        ),
        AppSpacing.h8,
        MouseRegion(
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 44,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(AppSpacing.radiusSm),
              border: Border.all(color: borderColor, width: _isHovered ? 1.5 : 1),
              boxShadow: _isHovered
                  ? [
                      BoxShadow(
                        color: (isDark ? Colors.black : AppColors.primary).withValues(alpha: isDark ? 0.25 : 0.06),
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      )
                    ]
                  : null,
            ),
            child: TextField(
              controller: widget.controller,
              onChanged: widget.onChanged,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w500,
                color: textColor,
              ),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: isDark ? AppColors.darkTextMuted : AppColors.lightTextMuted,
                ),
                prefixIcon: Icon(
                  widget.leadingIcon,
                  size: 18,
                  color: _isHovered ? (isDark ? AppColors.darkTextPrimary : AppColors.primary) : labelColor,
                ),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: InputBorder.none,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
