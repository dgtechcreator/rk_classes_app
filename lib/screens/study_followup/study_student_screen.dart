import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../services/study_followup_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import 'oral_message_sheet.dart';
import 'study_followup_screen.dart';

/// Find a student, then open [StudyStudentScreen] to add the follow-up.
class StudyStudentSearchScreen extends StatefulWidget {
  const StudyStudentSearchScreen({super.key});
  @override
  State<StudyStudentSearchScreen> createState() => _StudyStudentSearchScreenState();
}

class _StudyStudentSearchScreenState extends State<StudyStudentSearchScreen> {
  final _service = StudyFollowupService();
  final _ctrl = TextEditingController();
  Timer? _debounce;
  List<StudyStudentHit> _hits = [];
  bool _loading = false, _searched = false;
  String? _error;

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(q));
  }

  Future<void> _search(String q) async {
    if (q.trim().length < 2) {
      setState(() { _hits = []; _searched = false; _error = null; });
      return;
    }
    setState(() { _loading = true; _error = null; _searched = true; });
    try {
      final r = await _service.searchStudents(q);
      if (mounted) setState(() { _hits = r; _loading = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New study follow-up')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: _ctrl,
            autofocus: true,
            onChanged: _onChanged,
            decoration: const InputDecoration(labelText: 'Student / father / mother name or admission no.', prefixIcon: Icon(Icons.search)),
          ),
        ),
        Expanded(
          child: _loading
              ? const LoadingView()
              : _error != null
                  ? ErrorView(message: _error!, onRetry: () => _search(_ctrl.text))
                  : !_searched
                      ? const EmptyState(message: 'Type at least 2 characters to find the student.', icon: Icons.search)
                      : _hits.isEmpty
                          ? const EmptyState(message: 'No students found.', icon: Icons.person_off_outlined)
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
                              itemCount: _hits.length,
                              separatorBuilder: (_, _) => const SizedBox(height: 8),
                              itemBuilder: (_, i) {
                                final s = _hits[i];
                                return Container(
                                  decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.md), boxShadow: AppShadows.soft),
                                  child: ListTile(
                                    title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                                    subtitle: Text([s.admissionNo, s.group].where((e) => e.isNotEmpty).join(' · ')),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => StudyStudentScreen(studentId: s.studentId, openAdd: true))),
                                  ),
                                );
                              },
                            ),
        ),
      ]),
    );
  }
}

/// One student's study follow-up: totals, phone numbers, "Add follow-up", and the full detailed history (date + time, filters).
class StudyStudentScreen extends StatefulWidget {
  const StudyStudentScreen({super.key, required this.studentId, this.openAdd = false});
  final int studentId;
  final bool openAdd;
  @override
  State<StudyStudentScreen> createState() => _StudyStudentScreenState();
}

class _StudyStudentScreenState extends State<StudyStudentScreen> {
  final _service = StudyFollowupService();
  StudyStudent? _s;
  String? _kind;
  DateTime? _from, _to;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load().then((_) {
      if (widget.openAdd && mounted && _s != null) _add();
    });
  }

  Future<void> _load() async {
    setState(() { _loading = _s == null; _error = null; });
    try {
      final s = await _service.student(widget.studentId, kind: _kind, from: _from, to: _to);
      if (mounted) setState(() { _s = s; _loading = false; });
    } on ApiException catch (e) {
      if (mounted) setState(() { _error = e.message; _loading = false; });
    }
  }

  Future<void> _add() async {
    final subjects = await _service.subjects().catchError((_) => <String>[]);
    if (!mounted) return;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _AddSheet(studentId: widget.studentId, subjects: subjects),
    );
    if (ok == true) {
      if (mounted) showSnack(context, 'Follow-up saved.');
      _load();
    }
  }

  Future<void> _delete(StudyEntry e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this follow-up?'),
        content: e.parentNotified ? const Text('The parent notification of it is taken back too.') : null,
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: AppColors.danger))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.delete(e.id);
      _load();
    } on ApiException catch (x) {
      if (mounted) showSnack(context, x.message, isError: true);
    }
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

  String _last10(String p) {
    final d = p.replaceAll(RegExp(r'\D'), '');
    return d.length > 10 ? d.substring(d.length - 10) : d;
  }

  Widget _kindChip(String label, String? value) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ChoiceChip(label: Text(label), selected: _kind == value, onSelected: (_) { setState(() => _kind = value); _load(); }),
      );

  @override
  Widget build(BuildContext context) {
    final s = _s;
    final fmt = DateFormat('d MMM yyyy');
    return Scaffold(
      appBar: AppBar(title: Text(s?.name ?? 'Study Follow-up'), actions: [
        if (s != null) IconButton(icon: const Icon(Icons.send_rounded), tooltip: 'Oral test message', onPressed: () => showOralMessageSheet(context, [s.recipient])),
      ]),
      floatingActionButton: s == null ? null : FloatingActionButton.extended(onPressed: _add, icon: const Icon(Icons.add), label: const Text('Add follow-up')),
      body: _loading
          ? const LoadingView()
          : _error != null && s == null
              ? ErrorView(message: _error!, onRetry: _load)
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 96), children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.lg), boxShadow: AppShadows.soft),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${s!.admissionNo} · ${s.group}', style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
                        const SizedBox(height: 8),
                        Row(children: [
                          _fig('Calls', s.calls, AppColors.info),
                          _fig('Oral tests', s.orals, AppColors.violet),
                          _fig('Gave it', s.gave, AppColors.success),
                          _fig('Partly', s.partly, AppColors.warning),
                          _fig('Could not', s.couldNot, AppColors.danger),
                        ]),
                        const SizedBox(height: 6),
                        for (final p in s.phones)
                          Row(children: [
                            SizedBox(width: 58, child: Text(p.$1, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary))),
                            Expanded(child: Text(p.$2, style: const TextStyle(fontWeight: FontWeight.w700))),
                            IconButton(visualDensity: VisualDensity.compact, icon: const Icon(Icons.call, color: AppColors.info, size: 20), onPressed: () => launchUrl(Uri.parse('tel:${p.$2}'))),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.chat, color: Color(0xFF16A34A), size: 20),
                              onPressed: () => launchUrl(Uri.parse('https://wa.me/91${_last10(p.$2)}'), mode: LaunchMode.externalApplication),
                            ),
                          ]),
                      ]),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () => showOralMessageSheet(context, [s.recipient]),
                      icon: const Icon(Icons.send_rounded),
                      label: const Text('Send oral test message'),
                      style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(44)),
                    ),
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(children: [
                        _kindChip('All', null),
                        _kindChip('Parent calls', 'Call'),
                        _kindChip('Oral tests', 'Oral'),
                        const SizedBox(width: 6),
                        ActionChip(label: Text(_from == null ? 'From' : fmt.format(_from!)), onPressed: () => _pickDate(true)),
                        const SizedBox(width: 6),
                        ActionChip(label: Text(_to == null ? 'To' : fmt.format(_to!)), onPressed: () => _pickDate(false)),
                        if (_from != null || _to != null)
                          IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () { setState(() { _from = null; _to = null; }); _load(); }),
                      ]),
                    ),
                    SectionHeader(title: 'History (${s.history.length})'),
                    if (s.history.isEmpty) const EmptyState(message: 'No follow-up found.\nTap "Add follow-up".', icon: Icons.menu_book_outlined),
                    for (final h in s.history) StudyEntryCard(entry: h.$1, onDelete: h.$2 ? () => _delete(h.$1) : null),
                  ]),
                ),
    );
  }

  Widget _fig(String label, int v, Color c) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          Text('$v', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: c)),
        ]),
      );
}

class _AddSheet extends StatefulWidget {
  const _AddSheet({required this.studentId, required this.subjects});
  final int studentId;
  final List<String> subjects;
  @override
  State<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends State<_AddSheet> {
  final _service = StudyFollowupService();
  final _parentSaid = TextEditingController();
  final _notes = TextEditingController();
  final _subject = TextEditingController();
  final _topic = TextEditingController();
  final _marks = TextEditingController();
  final _outOf = TextEditingController(text: '10');
  bool _oral = false;
  String _mode = 'Call';
  String? _spoke, _category, _outcome, _result;
  DateTime _at = DateTime.now();
  DateTime? _next;
  bool _tellCall = false, _tellOral = true, _saving = false;

  @override
  void dispose() {
    for (final c in [_parentSaid, _notes, _subject, _topic, _marks, _outOf]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAt() async {
    final d = await showDatePicker(context: context, initialDate: _at, firstDate: DateTime.now().subtract(const Duration(days: 60)), lastDate: DateTime.now());
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_at));
    if (t == null) return;
    setState(() => _at = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _pickNext() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _next ?? DateTime.now().add(const Duration(days: 3)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (p != null) setState(() => _next = p);
  }

  String? _clean(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();

  Future<void> _save() async {
    final String? err;
    if (_oral) {
      err = _subject.text.trim().isEmpty ? 'Write the subject of the oral test.' : _result == null ? 'Choose the result of the oral test.' : null;
    } else {
      err = _outcome == null
          ? 'Choose how the follow-up ended.'
          : (_parentSaid.text.trim().isEmpty && _notes.text.trim().isEmpty)
              ? 'Write what the parent said, or what was discussed.'
              : null;
    }
    if (err != null) {
      showSnack(context, err, isError: true);
      return;
    }
    final marks = double.tryParse(_marks.text.trim());
    setState(() => _saving = true);
    try {
      await _service.add({
        'kind': _oral ? 'Oral' : 'Call',
        'studentId': widget.studentId,
        'followupAt': _at.toIso8601String(),
        'nextDate': _next == null ? null : StudyFollowupService.day(_next),
        'notifyParent': _oral ? _tellOral : _tellCall,
        if (_oral) ...{
          'subject': _subject.text.trim(),
          'topic': _clean(_topic),
          'result': _result,
          'marks': marks,
          'outOf': marks == null ? null : double.tryParse(_outOf.text.trim()),
          'notes': _clean(_notes),
        } else ...{
          'mode': _mode,
          'spokeTo': _spoke,
          'category': _category,
          'outcome': _outcome,
          'parentSaid': _clean(_parentSaid),
          'notes': _clean(_notes),
        },
      });
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        showSnack(context, e.message, isError: true);
      }
    }
  }

  Widget _label(String t) => Padding(padding: const EdgeInsets.only(top: 10, bottom: 2), child: Text(t, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)));

  Widget _chips(List<String> items, String? selected, void Function(String?) onPick) => Wrap(spacing: 6, children: [
        for (final m in items) ChoiceChip(label: Text(m), selected: selected == m, onSelected: (v) => onPick(v ? m : null)),
      ]);

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom + MediaQuery.of(context).padding.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('Add follow-up', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          const SizedBox(height: 10),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, icon: Icon(Icons.phone_in_talk_rounded), label: Text('Parent call')),
              ButtonSegment(value: true, icon: Icon(Icons.record_voice_over_rounded), label: Text('Oral test')),
            ],
            selected: {_oral},
            onSelectionChanged: (v) => setState(() => _oral = v.first),
          ),
          const SizedBox(height: 10),
          InkWell(
            onTap: _pickAt,
            child: InputDecorator(
              decoration: const InputDecoration(labelText: 'Done on', suffixIcon: Icon(Icons.schedule, size: 18)),
              child: Text(DateFormat('EEE, d MMM yyyy · h:mm a').format(_at)),
            ),
          ),
          if (!_oral) ...[
            _label('How *'),
            _chips(StudyFollowupService.modes, _mode, (v) => setState(() => _mode = v ?? _mode)),
            _label('Spoke to'),
            _chips(StudyFollowupService.spokeTo, _spoke, (v) => setState(() => _spoke = v)),
            _label('About'),
            _chips(StudyFollowupService.categories, _category, (v) => setState(() => _category = v)),
            _label('How it ended *'),
            _chips(StudyFollowupService.outcomes, _outcome, (v) => setState(() => _outcome = v)),
            const SizedBox(height: 10),
            TextField(controller: _parentSaid, maxLines: 2, maxLength: 1000, decoration: const InputDecoration(labelText: 'What the parent said', alignLabelWithHint: true, counterText: '')),
            const SizedBox(height: 10),
            TextField(controller: _notes, maxLines: 3, maxLength: 1500, decoration: const InputDecoration(labelText: 'What we told / discussed', alignLabelWithHint: true, counterText: '')),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _tellCall,
              onChanged: (v) => setState(() => _tellCall = v ?? false),
              title: const Text('Also send "what we told" to the parent as a notification', style: TextStyle(fontSize: 13)),
            ),
          ] else ...[
            const SizedBox(height: 10),
            TextField(controller: _subject, maxLength: 100, decoration: const InputDecoration(labelText: 'Subject *', counterText: '')),
            if (widget.subjects.isNotEmpty)
              SizedBox(
                height: 40,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  for (final s in widget.subjects)
                    Padding(padding: const EdgeInsets.only(right: 6), child: ActionChip(label: Text(s), onPressed: () => setState(() => _subject.text = s))),
                ]),
              ),
            const SizedBox(height: 6),
            TextField(controller: _topic, maxLength: 200, decoration: const InputDecoration(labelText: 'Topic', counterText: '')),
            _label('Result *'),
            _chips(StudyFollowupService.results, _result, (v) => setState(() => _result = v)),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(child: TextField(controller: _marks, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Marks (optional)'))),
              const SizedBox(width: 10),
              Expanded(child: TextField(controller: _outOf, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Out of'))),
            ]),
            const SizedBox(height: 10),
            TextField(controller: _notes, maxLines: 2, maxLength: 1500, decoration: const InputDecoration(labelText: 'Remark for the parent (optional)', alignLabelWithHint: true, counterText: '')),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: _tellOral,
              onChanged: (v) => setState(() => _tellOral = v ?? false),
              title: const Text('Send this result to the parent as a notification', style: TextStyle(fontSize: 13)),
            ),
          ],
          const SizedBox(height: 4),
          InkWell(
            onTap: _pickNext,
            child: InputDecorator(
              decoration: InputDecoration(
                labelText: 'Follow up again on',
                suffixIcon: _next == null
                    ? const Icon(Icons.calendar_today_outlined, size: 18)
                    : IconButton(icon: const Icon(Icons.close_rounded, size: 18), onPressed: () => setState(() => _next = null)),
              ),
              child: Text(_next == null ? 'Not set' : DateFormat('EEE, d MMM yyyy').format(_next!)),
            ),
          ),
          const SizedBox(height: 16),
          ElevatedButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Save follow-up'),
          ),
        ]),
      ),
    );
  }
}
