import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// What a Top Students percentage is out of.
enum RankBasis {
  classTotal('class', 'Class total', 'All tests of the class', Icons.layers_rounded),
  batchTests('batch', 'Batch tests', "Tests of the student's batch", Icons.groups_rounded);

  const RankBasis(this.apiValue, this.title, this.hint, this.icon);
  final String apiValue, title, hint;
  final IconData icon;

  static RankBasis fromApi(String? v) => v == 'batch' ? batchTests : classTotal;
}

/// Two side-by-side choices; the selected one is filled with the brand colour.
class RankBasisSwitch extends StatelessWidget {
  const RankBasisSwitch({super.key, required this.value, required this.onChanged});
  final RankBasis value;
  final ValueChanged<RankBasis> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        boxShadow: AppShadows.soft,
      ),
      child: Row(children: [for (final b in RankBasis.values) Expanded(child: _choice(b))]),
    );
  }

  Widget _choice(RankBasis b) {
    final on = b == value;
    final fg = on ? Colors.white : AppColors.textPrimary;
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: on ? null : () => onChanged(b),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            gradient: on ? AppGradients.primarySheen : null,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(color: on ? Colors.white.withValues(alpha: 0.2) : AppColors.infoSoft, shape: BoxShape.circle),
              child: Icon(b.icon, size: 18, color: on ? Colors.white : AppColors.info),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: fg)),
                Text(b.hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 10.5, height: 1.2, color: on ? Colors.white.withValues(alpha: 0.85) : AppColors.textSecondary)),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
