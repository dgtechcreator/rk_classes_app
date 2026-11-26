import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/api_client.dart';
import '../../core/session.dart';
import '../../models/lookup.dart';
import '../../models/marks.dart';
import '../../models/toppers.dart';
import '../../services/lookup_service.dart';
import '../../services/marks_service.dart';
import '../../widgets/common.dart';
import '../../widgets/rank_basis_switch.dart';
import '../../widgets/subject_picker.dart';
import '../../widgets/toppers_card.dart';
import '../../widgets/app_dropdown.dart';

/// Admin / staff view of everyone's rankers — mirrors Marks → Top 5 Students on the web (Overall, Class-wise,
/// Test-wise and Subject-wise Top 5, optionally narrowed to one class / medium). Parents only ever see the
/// Top 5 of their own child's class (Grades tab), never this screen.
class TopStudentsScreen extends StatefulWidget {
  const TopStudentsScreen({super.key});

  @override
  State<TopStudentsScreen> createState() => _TopStudentsScreenState();
}

class _TopStudentsScreenState extends State<TopStudentsScreen> {
  final _marks = MarksService();
  final _lookup = LookupService();
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _loading = true;
  String? _error;
  List<LookupItem> _classes = [], _sections = [];
  int? _classId, _sectionId;
  TopStudentsResult? _result;
  int _view = 0; // 0 overall, 1 class-wise, 2 test-wise, 3 subject-wise
  RankBasis _basis = RankBasis.classTotal;
  int _request = 0;
  static const _basisKey = 'topStudentsBasis';
  String? _subject; // the subject picked in the Subject view; null = all subjects

  /// The subjects that have a ranking for the chosen class / medium.
  List<String> get _subjects => (_result?.subjectwiseTop5.entries.where((e) => e.value.isNotEmpty).map((e) => e.key.trim()).toList() ?? [])
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    // the last choice is remembered on this phone
    _basis = RankBasis.fromApi((await SharedPreferences.getInstance()).getString(_basisKey));
    try {
      final classes = await _lookup.getClasses();
      final sections = await _lookup.getSections();
      if (!mounted) return;
      setState(() { _classes = classes; _sections = sections; });
    } on ApiException {
      // filters just stay empty; the ranking itself can still load
    }
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() { _loading = true; _error = null; });
    try {
      final r = await _marks.getTopStudents(classId: _classId, sectionId: _sectionId, basis: _basis.apiValue);
      // a slower answer for a choice that is no longer selected is dropped
      if (mounted && request == _request) {
        setState(() {
          _result = r;
          _loading = false;
          if (!_subjects.contains(_subject)) _subject = null; // the new class may not have that subject
        });
      }
    } on ApiException catch (e) {
      if (mounted && request == _request) setState(() { _error = e.message; _loading = false; });
    }
  }

  void _setBasis(RankBasis b) {
    setState(() => _basis = b);
    SharedPreferences.getInstance().then((p) => p.setString(_basisKey, b.apiValue));
    _load();
  }

  TopperSection _section(List<TopStudentRow> rows) => TopperSection(
        ranked: rows.length,
        top: rows
            .map((r) => TopperRow(
                  rank: r.rank,
                  fullName: r.fullName,
                  percentage: r.percentage,
                  totalObtained: r.totalObtained,
                  totalMax: r.totalMax,
                  isMe: false,
                  // a class-wise list is one class; the others can mix classes, so each name says which
                  detail: _view == 1 ? null : r.classLabel,
                ))
            .toList(),
      );

  Widget _dropdown(String label, int? value, List<LookupItem> items, ValueChanged<int?> onChanged) {
    return AppDropdown<int?>(
      isExpanded: true,
      initialValue: items.any((e) => e.id == value) ? value : null,
      decoration: InputDecoration(labelText: label),
      items: [
        const DropdownMenuItem<int?>(value: null, child: Text('All')),
        ...items.map((e) => DropdownMenuItem<int?>(value: e.id, child: Text(e.name.trim(), overflow: TextOverflow.ellipsis))),
      ],
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    if (!session.hasPerm('marks_topstudents')) {
      return Scaffold(
        appBar: AppBar(title: const Text('Top Students')),
        body: const EmptyState(message: 'You do not have permission to view top students.', icon: Icons.lock_outline),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Top Students')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Row(
              children: [
                Expanded(child: _dropdown('Class', _classId, _classes, (v) { setState(() => _classId = v); _load(); })),
                const SizedBox(width: 12),
                Expanded(child: _dropdown('Medium', _sectionId, _sections, (v) { setState(() => _sectionId = v); _load(); })),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<int>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: 0, label: Text('Overall')),
                  ButtonSegment(value: 1, label: Text('Class')),
                  ButtonSegment(value: 2, label: Text('Test')),
                  ButtonSegment(value: 3, label: Text('Subject')),
                ],
                selected: {_view},
                onSelectionChanged: (s) => setState(() => _view = s.first),
              ),
            ),
          ),
          // A single test's ranking is the same either way, so the choice is not shown there.
          if (_view != 2)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
              child: RankBasisSwitch(value: _basis, onChanged: _setBasis),
            ),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) return const LoadingView();
    if (_error != null) return ErrorView(message: _error!, onRetry: _load);
    final r = _result;
    if (r == null) return const EmptyState(message: 'No data.', icon: Icons.emoji_events_outlined);

    final Map<String, List<TopStudentRow>> groups = switch (_view) {
      0 => {'Overall Top 5': r.overallTop5},
      1 => r.classwiseTop5,
      2 => r.testwiseTop5,
      _ => r.subjectwiseTop5,
    };
    // Search shows only the matching students (their rank stays what it really is) - or a whole group when its class / test / subject name matches.
    final entries = <MapEntry<String, List<TopStudentRow>>>[];
    for (final e in groups.entries) {
      if (e.value.isEmpty) continue;
      if (_q.trim().isEmpty || matchesSearch(_q, [e.key])) { entries.add(e); continue; }
      final hit = e.value.where((x) => matchesSearch(_q, [x.fullName])).toList();
      if (hit.isNotEmpty) entries.add(MapEntry(e.key, hit));
    }
    if (groups.values.every((v) => v.isEmpty)) {
      return const EmptyState(message: 'No marks recorded for this selection yet.', icon: Icons.emoji_events_outlined);
    }
    // Subject view: one subject picked = only its Top 5.
    if (_view == 3 && _subject != null) entries.retainWhere((e) => e.key.trim() == _subject);
    if (_view == 3) entries.sort((a, b) => a.key.trim().toLowerCase().compareTo(b.key.trim().toLowerCase()));
    return Column(children: [
      if (_view == 3) SubjectPicker(subjects: _subjects, selected: _subject, onSelected: (s) => setState(() => _subject = s)),
      ListSearchField(
          controller: _search,
          onChanged: (v) => setState(() => _q = v),
          hint: _view == 3 && _subject != null ? 'Search student...' : 'Search student, class, test or subject...'),
      Expanded(child: entries.isEmpty ? const EmptyState(message: 'Nothing matches your search.', icon: Icons.search_off_rounded) : _toppersList(entries)),
    ]);
  }

  Widget _toppersList(List<MapEntry<String, List<TopStudentRow>>> entries) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        itemCount: entries.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final e = entries[i];
          return ToppersCard(
            title: _view == 0 ? 'Top 5 — all tests combined' : _view == 3 ? '${e.key.trim()} — Top 5' : e.key.trim(),
            subtitle: _view == 3 && _classId == null ? 'All classes · choose a Class above for one class' : null,
            section: _section(e.value),
          );
        },
      ),
    );
  }
}
