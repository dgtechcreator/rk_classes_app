import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// A scrolling row of subject pills: "All subjects" and one per subject; the selected one is filled.
class SubjectPicker extends StatelessWidget {
  const SubjectPicker({super.key, required this.subjects, required this.selected, required this.onSelected});
  final List<String> subjects;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
        for (final s in <String?>[null, ...subjects])
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 3, bottom: 3),
            child: _pill(s),
          ),
      ]),
    );
  }

  Widget _pill(String? subject) {
    final on = subject == selected;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        onTap: () => onSelected(subject),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: on ? AppGradients.primarySheen : null,
            color: on ? null : AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: on ? Colors.transparent : AppColors.borderNeutral),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(subject == null ? Icons.apps_rounded : Icons.menu_book_rounded, size: 15, color: on ? Colors.white : AppColors.info),
            const SizedBox(width: 6),
            Text(subject ?? 'All subjects', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: on ? Colors.white : AppColors.textPrimary)),
          ]),
        ),
      ),
    );
  }
}
