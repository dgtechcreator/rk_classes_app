import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../services/study_followup_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/class_groups.dart';
import '../../widgets/common.dart';
import 'oral_message_sheet.dart';
import 'study_student_screen.dart';

/// Study follow-up, batch wise: class + medium cards (as in Fee Structure); a card opens the class with its batches.
class StudyBatchTab extends StatefulWidget {
  const StudyBatchTab({super.key});
  @override
  State<StudyBatchTab> createState() => _StudyBatchTabState();
}

class _StudyBatchTabState extends State<StudyBatchTab> with AutomaticKeepAliveClientMixin {
  List<StudyBatchStudent>? _all;
  String? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);
    try {
      final all = await StudyFollowupService().batchStudents();
      if (mounted) setState(() => _all = all);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final all = _all;
    if (_error != null && all == null) return ErrorView(message: _error!, onRetry: _load);
    if (all == null) return const LoadingView();
    final groups = groupByClass(all, (s) => s.className, (s) => s.sectionName);
    return RefreshIndicator(
      onRefresh: _load,
      child: groups.isEmpty
          ? ListView(children: const [SizedBox(height: 60), EmptyState(message: 'No students found.', icon: Icons.groups_outlined)])
          : ListView(padding: const EdgeInsets.fromLTRB(12, 10, 12, 96), children: [
              for (final g in groups)
                ClassGroupCard(
                  title: g.title,
                  subtitle: [
                    '${g.rows.length} students',
                    if (batchesOf(g.rows, (s) => s.batchName).length > 1) batchesOf(g.rows, (s) => s.batchName).join(', '),
                  ].join(' · '),
                  pills: [
                    ('Followed up ${g.rows.where((s) => s.calls + s.orals > 0).length}', AppColors.success),
                    ('Oral tests ${g.rows.fold(0, (a, s) => a + s.orals)}', AppColors.violet),
                    if (g.rows.any((s) => s.due)) ('Due ${g.rows.where((s) => s.due).length}', AppColors.danger),
                  ],
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudyClassScreen(className: g.className, sectionName: g.sectionName)));
                    if (mounted) _load();
                  },
                ),
            ]),
    );
  }
}

/// The students of one class + medium: batch chips, search, quick filters, and the oral test message to all or to the ticked ones.
class StudyClassScreen extends StatefulWidget {
  const StudyClassScreen({super.key, required this.className, required this.sectionName});
  final String className, sectionName;
  @override
  State<StudyClassScreen> createState() => _StudyClassScreenState();
}

class _StudyClassScreenState extends State<StudyClassScreen> {
  final _search = TextEditingController();
  List<StudyBatchStudent>? _all;
  String? _error, _batch, _filter;
  String _q = '';
  final _ticked = <int>{};

  static const _filters = ['Follow-up due', 'Not followed up', 'Oral not given'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);
    try {
      final all = await StudyFollowupService().batchStudents();
      if (mounted) {
        setState(() => _all = all.where((s) => s.className.trim() == widget.className && s.sectionName.trim() == widget.sectionName).toList());
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  bool _matches(StudyBatchStudent s) =>
      (_batch == null || s.batchName.trim() == _batch) &&
      switch (_filter) {
        'Follow-up due' => s.due,
        'Not followed up' => s.calls + s.orals == 0,
        'Oral not given' => s.lastOral?.result == 'Could not give',
        _ => true,
      } &&
      matchesSearch(_q, [s.name, s.admissionNo, s.batchName]);

  @override
  Widget build(BuildContext context) {
    final all = _all;
    final shown = all == null ? <StudyBatchStudent>[] : all.where(_matches).toList();
    final ticked = shown.where((s) => _ticked.contains(s.studentId)).toList();
    final target = ticked.isEmpty ? shown : ticked;
    return Scaffold(
      appBar: AppBar(title: Text(classTitle(widget.className, widget.sectionName))),
      bottomNavigationBar: target.isEmpty
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: FilledButton.icon(
                  onPressed: () => showOralMessageSheet(context, target),
                  icon: const Icon(Icons.send_rounded),
                  label: Text('Oral test message to ${ticked.isEmpty ? 'all' : 'selected'} (${target.length})'),
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                ),
              ),
            ),
      body: _error != null && all == null
          ? ErrorView(message: _error!, onRetry: _load)
          : all == null
              ? const LoadingView()
              : Column(children: [
                  ListSearchField(controller: _search, onChanged: (v) => setState(() => _q = v), hint: 'Search student, admission no...'),
                  BatchChips(batches: batchesOf(all, (s) => s.batchName), selected: _batch, onSelected: (b) => setState(() => _batch = b)),
                  SizedBox(
                    height: 46,
                    child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
                      for (final f in _filters)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: FilterChip(label: Text(f), selected: _filter == f, onSelected: (on) => setState(() => _filter = on ? f : null)),
                        ),
                    ]),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(children: [
                      Expanded(child: Text('${shown.length} students · tick to message only some', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
                      if (_ticked.isNotEmpty) TextButton(onPressed: () => setState(_ticked.clear), child: const Text('Clear ticks')),
                    ]),
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: _load,
                      child: shown.isEmpty
                          ? ListView(children: const [SizedBox(height: 60), EmptyState(message: 'No students match.', icon: Icons.groups_outlined)])
                          : ListView.builder(
                              padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                              itemCount: shown.length,
                              itemBuilder: (_, i) => _tile(shown[i]),
                            ),
                    ),
                  ),
                ]),
    );
  }

  Widget _tile(StudyBatchStudent s) {
    final o = s.lastOral;
    final day = DateFormat('d MMM');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        contentPadding: const EdgeInsets.only(left: 4, right: 10),
        leading: Checkbox(
          value: _ticked.contains(s.studentId),
          onChanged: (v) => setState(() => v == true ? _ticked.add(s.studentId) : _ticked.remove(s.studentId)),
        ),
        title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
        subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${s.batchName.isEmpty ? '' : '${s.batchName} · '}${s.calls} call${s.calls == 1 ? '' : 's'} · ${s.orals} oral test${s.orals == 1 ? '' : 's'}',
              style: const TextStyle(fontSize: 12)),
          if (o != null)
            Text('Last oral${o.date == null ? '' : ' ${day.format(o.date!)}'}: ${o.subject ?? ''} - ${o.result ?? ''}${o.score.isEmpty ? '' : ' (${o.score})'}',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: o.result == 'Could not give' ? AppColors.danger : AppColors.violet)),
          if (s.due && s.nextDate != null)
            Text('Follow-up due since ${day.format(s.nextDate!)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.danger)),
        ]),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        onTap: () async {
          await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudyStudentScreen(studentId: s.studentId)));
          if (mounted) _load();
        },
      ),
    );
  }
}
