import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// One class + medium - the grouping of the Fee Structure screen, used by the other batch-wise screens too.
class ClassGroup<T> {
  ClassGroup(this.className, this.sectionName, this.rows);
  final String className, sectionName;
  final List<T> rows;

  String get title => classTitle(className, sectionName);
}

String classTitle(String className, String sectionName) {
  final parts = [className.trim(), sectionName.trim()].where((e) => e.isNotEmpty);
  return parts.isEmpty ? 'No class' : parts.join(' · ');
}

/// 5th, 6th ... 10th, 11th in class order (not alphabetical), then by medium.
int compareClasses(String classA, String sectionA, String classB, String sectionB) {
  int number(String c) => int.tryParse(RegExp(r'\d+').firstMatch(c)?.group(0) ?? '') ?? 999;
  final byNumber = number(classA).compareTo(number(classB));
  if (byNumber != 0) return byNumber;
  final byName = classA.compareTo(classB);
  return byName != 0 ? byName : sectionA.compareTo(sectionB);
}

List<ClassGroup<T>> groupByClass<T>(Iterable<T> rows, String Function(T) className, String Function(T) sectionName) {
  final map = <(String, String), List<T>>{};
  for (final r in rows) {
    map.putIfAbsent((className(r).trim(), sectionName(r).trim()), () => []).add(r);
  }
  return [for (final e in map.entries) ClassGroup(e.key.$1, e.key.$2, e.value)]
    ..sort((a, b) => compareClasses(a.className, a.sectionName, b.className, b.sectionName));
}

/// The batch names present in a class (Morning, Evening ...), for [BatchChips].
List<String> batchesOf<T>(Iterable<T> rows, String Function(T) batch) =>
    (rows.map((r) => batch(r).trim()).where((b) => b.isNotEmpty).toSet().toList())..sort();

/// "All / Morning / Evening" chips; hidden when the class has only one batch.
class BatchChips extends StatelessWidget {
  const BatchChips({super.key, required this.batches, required this.selected, required this.onSelected});
  final List<String> batches;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) {
    if (batches.length < 2) return const SizedBox.shrink();
    return SizedBox(
      height: 46,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
        for (final b in <String?>[null, ...batches])
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(label: Text(b ?? 'All batches'), selected: selected == b, onSelected: (_) => onSelected(b)),
          ),
      ]),
    );
  }
}

/// A class card in the style of the Fee Structure screen: title, one line, coloured pills.
class ClassGroupCard extends StatelessWidget {
  const ClassGroupCard({super.key, required this.title, required this.subtitle, this.pills = const [], required this.onTap});
  final String title, subtitle;
  final List<(String, Color)> pills;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                const SizedBox(height: 2),
                Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                if (pills.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, runSpacing: 6, children: [
                    for (final p in pills)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(color: p.$2.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.pill)),
                        child: Text(p.$1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.$2)),
                      ),
                  ]),
                ],
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
          ]),
        ),
      ),
    );
  }
}
