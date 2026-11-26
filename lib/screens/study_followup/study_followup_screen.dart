import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../services/study_followup_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/common.dart';
import 'study_batch_view.dart';
import 'study_student_screen.dart';

Color resultColor(String? r) => switch (r) {
      'Gave it' => AppColors.success,
      'Partly' => AppColors.warning,
      'Could not give' => AppColors.danger,
      _ => AppColors.textSecondary,
    };

/// Study follow-up summary: every parent call / oral test (date + time wise) and the students behind them (student wise).
/// Filters: dates (quick chips + from / to), type, oral result, search. Tap a student for the full detail and to add a follow-up.
class StudyFollowupScreen extends StatefulWidget {
  const StudyFollowupScreen({super.key});
  @override
  State<StudyFollowupScreen> createState() => _StudyFollowupScreenState();
}

class _StudyFollowupScreenState extends State<StudyFollowupScreen> {
  final _service = StudyFollowupService();
  final _search = TextEditingController();
  Timer? _debounce;
  StudySummary? _data;
  String? _kind, _result, _status;
  late DateTime? _from = _today().subtract(const Duration(days: 29));
  DateTime? _to = _today();
  bool _loading = true;
  String? _error;

  static DateTime _today() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() { _loading = _data == null; _error = null; });
    try {
      final d = await _service.summary(q: _search.text, kind: _kind, result: _result, status: _status, from: _from, to: _to);
      if (mounted) setState(() { _data = d; _loading = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  Future<void> _export() async {
    final url = _service.exportUrl(q: _search.text, kind: _kind, result: _result, status: _status, from: _from, to: _to);
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) showSnack(context, 'Could not open the Excel file.', isError: true);
  }

  Future<void> _pickDate(bool isFrom) async {
    final p = await showDatePicker(
      context: context,
      initialDate: (isFrom ? _from : _to) ?? DateTime.now(),
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (p != null) {
      setState(() { if (isFrom) { _from = p; } else { _to = p; } });
      _load();
    }
  }

  void _preset(DateTime? from, DateTime? to) {
    setState(() { _from = from; _to = to; });
    _load();
  }

  bool _isPreset(DateTime? from, DateTime? to) => _from == from && _to == to;

  Widget _presetChip(String label, DateTime? from, DateTime? to) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(label), selected: _isPreset(from, to), onSelected: (_) => _preset(from, to)),
      );

  Widget _kindChip(String label, String? value) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(label), selected: _kind == value, onSelected: (_) { setState(() => _kind = value); _load(); }),
      );

  Future<void> _newFollowup() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StudyStudentSearchScreen()));
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    final t = _today();
    final fmt = DateFormat('d MMM yyyy');
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Study Follow-up'),
          actions: [IconButton(icon: const Icon(Icons.file_download_outlined), tooltip: 'Export to Excel', onPressed: _export)],
          bottom: TabBar(isScrollable: true, tabAlignment: TabAlignment.start, tabs: [
            const Tab(text: 'Batch wise'),
            Tab(text: 'Date & time${d == null ? '' : ' (${d.total})'}'),
            Tab(text: 'Student wise${d == null ? '' : ' (${d.students})'}'),
          ]),
        ),
        floatingActionButton: FloatingActionButton.extended(onPressed: _newFollowup, icon: const Icon(Icons.add), label: const Text('New follow-up')),
        // The date / type filters belong to the two follow-up lists, so the batch-wise tab shows without them.
        body: Builder(builder: (context) {
          final tabs = DefaultTabController.of(context);
          return AnimatedBuilder(
            animation: tabs,
            builder: (context, _) => Column(children: [
          if (tabs.index != 0) ...[
          ListSearchField(
            controller: _search,
            onChanged: (_) { _debounce?.cancel(); _debounce = Timer(const Duration(milliseconds: 400), _load); },
            hint: 'Search student, subject, topic, notes...',
          ),
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              _presetChip('Today', t, t),
              _presetChip('Yesterday', t.subtract(const Duration(days: 1)), t.subtract(const Duration(days: 1))),
              _presetChip('7 days', t.subtract(const Duration(days: 6)), t),
              _presetChip('30 days', t.subtract(const Duration(days: 29)), t),
              _presetChip('This month', DateTime(t.year, t.month, 1), t),
              _presetChip('All time', null, null),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 2),
            child: Row(children: [
              ActionChip(label: Text(_from == null ? 'From' : fmt.format(_from!)), onPressed: () => _pickDate(true)),
              const SizedBox(width: 6),
              ActionChip(label: Text(_to == null ? 'To' : fmt.format(_to!)), onPressed: () => _pickDate(false)),
              const Spacer(),
              FilterChip(
                label: const Text('Due'),
                selected: _status == 'due',
                onSelected: (v) { setState(() => _status = v ? 'due' : null); _load(); },
              ),
            ]),
          ),
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 12), children: [
              _kindChip('All', null),
              _kindChip('Parent calls', 'Call'),
              _kindChip('Oral tests', 'Oral'),
              const SizedBox(width: 6),
              SizedBox(
                width: 170,
                child: AppDropdown<String?>(
                  initialValue: _result,
                  decoration: const InputDecoration(labelText: 'Oral result', isDense: true),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Any result')),
                    for (final r in StudyFollowupService.results) DropdownMenuItem<String?>(value: r, child: Text(r)),
                  ],
                  onChanged: (v) { setState(() => _result = v); _load(); },
                ),
              ),
            ]),
          ),
          if (d != null) _kpis(d),
          ],
          Expanded(
            child: TabBarView(children: [const StudyBatchTab(), _listTab(d, _entriesTab), _listTab(d, _studentsTab)]),
          ),
        ]),
          );
        }),
      ),
    );
  }

  Widget _listTab(StudySummary? d, Widget Function(StudySummary?) build) => _loading
      ? const LoadingView()
      : _error != null && d == null
          ? ErrorView(message: _error!, onRetry: _load)
          : build(d);

  Widget _kpis(StudySummary d) {
    Widget k(String label, int v, Color c) => Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('$v', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: c)),
            Text(label, style: const TextStyle(fontSize: 10.5, color: AppColors.textSecondary)),
          ]),
        );
    return SizedBox(
      height: 46,
      child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.fromLTRB(16, 4, 16, 0), children: [
        k('Calls', d.calls, AppColors.info),
        k('Oral tests', d.orals, AppColors.violet),
        k('Gave it', d.gave, AppColors.success),
        k('Partly', d.partly, AppColors.warning),
        k('Could not', d.couldNot, AppColors.danger),
        k('Students', d.students, AppColors.textPrimary),
        k('Due', d.dueStudents, AppColors.danger),
      ]),
    );
  }

  Widget _entriesTab(StudySummary? d) => RefreshIndicator(
        onRefresh: _load,
        child: d == null || d.entries.isEmpty
            ? ListView(children: const [SizedBox(height: 60), EmptyState(message: 'No follow-up in this period.\nTap "New follow-up" to add one.', icon: Icons.menu_book_outlined)])
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                itemCount: d.entries.length,
                itemBuilder: (_, i) {
                  final e = d.entries[i];
                  final showDay = i == 0 || !_sameDay(d.entries[i - 1].at, e.at);
                  return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (showDay)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(2, 10, 0, 6),
                        child: Text(DateFormat('EEEE, d MMM yyyy').format(e.at), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.textSecondary)),
                      ),
                    StudyEntryCard(entry: e, showStudent: true, onTap: () => _openStudent(e.studentId)),
                  ]);
                },
              ),
      );

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _openStudent(int id) async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudyStudentScreen(studentId: id)));
    if (mounted) _load();
  }

  Widget _studentsTab(StudySummary? d) => RefreshIndicator(
        onRefresh: _load,
        child: d == null || d.studentRows.isEmpty
            ? ListView(children: const [SizedBox(height: 60), EmptyState(message: 'No students in this period.', icon: Icons.groups_outlined)])
            : ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                itemCount: d.studentRows.length,
                itemBuilder: (_, i) => _studentTile(d.studentRows[i]),
              ),
      );

  Widget _studentTile(StudyStudentRow r) {
    final dt = DateFormat('d MMM, h:mm a');
    final l = r.last;
    final c = r.due ? AppColors.danger : AppColors.violet;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadows.soft,
        border: Border(left: BorderSide(color: c, width: 4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: () => _openStudent(r.studentId),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(r.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5))),
              if (r.due)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: const Text('Follow-up due', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: AppColors.danger)),
                ),
            ]),
            Text('${r.group}${r.phone.isEmpty ? '' : ' · ${r.phone}'}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Text(
              '${r.calls} call${r.calls == 1 ? '' : 's'} · ${r.orals} oral test${r.orals == 1 ? '' : 's'}'
              '${r.orals == 0 ? '' : '  (✓ ${r.gave}  ~ ${r.partly}  ✗ ${r.couldNot})'}',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
            if (l != null)
              Text(
                'Last: ${dt.format(l.at)} · ${l.isOral ? 'Oral - ${l.subject ?? ''}' : 'Parent call'}',
                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
            if (r.nextDate != null)
              Text('Follow up again: ${DateFormat('d MMM yyyy').format(r.nextDate!)}', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: r.due ? AppColors.danger : AppColors.info)),
          ]),
        ),
      ),
    );
  }
}

/// One follow-up as a card (used by the summary and by the student page). [showStudent] adds the student's name on top.
class StudyEntryCard extends StatelessWidget {
  const StudyEntryCard({super.key, required this.entry, this.showStudent = false, this.onTap, this.onDelete});
  final StudyEntry entry;
  final bool showStudent;
  final VoidCallback? onTap, onDelete;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final oral = e.isOral;
    final accent = oral ? AppColors.violet : AppColors.info;
    final time = DateFormat(showStudent ? 'h:mm a' : 'd MMM yyyy, h:mm a').format(e.at);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: AppShadows.soft,
        border: Border(left: BorderSide(color: accent, width: 4)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.md),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(oral ? Icons.record_voice_over_rounded : Icons.phone_in_talk_rounded, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  showStudent ? e.studentName : '$time · ${oral ? 'Oral test' : 'Parent call'}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                ),
              ),
              if (showStudent) Text(time, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
              if (onDelete != null)
                IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, color: AppColors.danger, size: 20), onPressed: onDelete)
              else
                const SizedBox(width: 6),
            ]),
            if (showStudent && e.group.isNotEmpty) Text(e.group, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 2),
            if (oral) ...[
              Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                Text('${e.subject ?? ''}${(e.topic ?? '').isEmpty ? '' : ' - ${e.topic}'}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: resultColor(e.result).withValues(alpha: 0.13), borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: Text(e.result ?? '', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800, color: resultColor(e.result))),
                ),
                if (e.score.isNotEmpty) Text(e.score, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
              ]),
              if ((e.notes ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text('Remark: ${e.notes}', style: const TextStyle(fontSize: 12.5))),
            ] else ...[
              Text('${e.category ?? 'Studies'} · ${e.outcome ?? ''}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
              if ((e.parentSaid ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text('Parent said: ${e.parentSaid}', style: const TextStyle(fontSize: 12.5))),
              if ((e.notes ?? '').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text('We told: ${e.notes}', style: const TextStyle(fontSize: 12.5))),
            ],
            const SizedBox(height: 3),
            Text(
              'by ${e.followedByName.isEmpty ? '-' : e.followedByName}${oral ? '' : ' · ${e.mode ?? ''}${e.spokeTo == null ? '' : ' · spoke to ${e.spokeTo}'}'}${e.parentNotified ? ' · ✓ parent notified' : ''}',
              style: TextStyle(fontSize: 11.5, color: e.parentNotified ? AppColors.success : AppColors.textSecondary),
            ),
            if (e.nextDate != null)
              Text('Follow up again: ${DateFormat('d MMM yyyy').format(e.nextDate!)}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: AppColors.info)),
          ]),
        ),
      ),
    );
  }
}
