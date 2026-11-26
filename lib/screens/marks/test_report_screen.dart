import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../services/class_report_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/class_groups.dart';
import '../../widgets/common.dart';
import '../../widgets/excel_download.dart';

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

Color _pctColor(double p) => p >= 60 ? AppColors.success : p >= 35 ? AppColors.warning : AppColors.danger;

String _paperTitle(ReportPaper p) => '${p.subjectName} · ${p.examName}';

String _paperDate(ReportPaper p) => p.testDate == null ? 'No date' : DateFormat('d MMM yyyy').format(p.testDate!);

/// Test reports, class wise: one card per class + medium; a card opens the complete report of that class.
class TestReportScreen extends StatefulWidget {
  const TestReportScreen({super.key});
  @override
  State<TestReportScreen> createState() => _TestReportScreenState();
}

class _TestReportScreenState extends State<TestReportScreen> {
  List<ClassReportCard>? _classes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _error = null);
    try {
      final c = await ClassReportService().classes();
      c.sort((a, b) => compareClasses(a.className, a.sectionName, b.className, b.sectionName));
      if (mounted) setState(() => _classes = c);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final classes = _classes;
    return Scaffold(
      appBar: AppBar(title: const Text('Test Reports')),
      body: _error != null && classes == null
          ? ErrorView(message: _error!, onRetry: _load)
          : classes == null
              ? const LoadingView()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: classes.isEmpty
                      ? ListView(children: const [SizedBox(height: 60), EmptyState(message: 'No classes found.', icon: Icons.assessment_outlined)])
                      : ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
                          for (final c in classes)
                            ClassGroupCard(
                              title: classTitle(c.className, c.sectionName),
                              subtitle: '${c.students} students · ${c.papers} test paper${c.papers == 1 ? '' : 's'}',
                              pills: c.papers == 0
                                  ? [('No marks entered yet', AppColors.textSecondary)]
                                  : [('Class average ${_n(c.average)}%', _pctColor(c.average)), ('Appeared ${c.appeared}', AppColors.info)],
                              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => ClassReportDetailScreen(card: c))),
                            ),
                        ]),
                ),
    );
  }
}

/// The complete report of one class: "Students" (everybody's total, %, rank) and "Tests" (every paper).
class ClassReportDetailScreen extends StatefulWidget {
  const ClassReportDetailScreen({super.key, required this.card});
  final ClassReportCard card;
  @override
  State<ClassReportDetailScreen> createState() => _ClassReportDetailScreenState();
}

class _ClassReportDetailScreenState extends State<ClassReportDetailScreen> {
  final _search = TextEditingController();
  ClassReport? _report;
  String? _error, _batch;
  String _q = '';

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
      final r = await ClassReportService().report(widget.card.classId, widget.card.sectionId);
      if (mounted) setState(() => _report = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  List<ReportStudent> get _inBatch => (_report?.students ?? const <ReportStudent>[]).where((s) => _batch == null || s.batchName == _batch).toList();

  @override
  Widget build(BuildContext context) {
    final r = _report;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(classTitle(widget.card.className, widget.card.sectionName)),
          actions: [
            ExcelButton(
              path: '/api/exports/class-report',
              query: () => {'classId': widget.card.classId, 'sectionId': widget.card.sectionId, 'batchName': _batch},
            ),
          ],
          bottom: TabBar(tabs: [
            Tab(text: 'Students${r == null ? '' : ' (${_inBatch.length})'}'),
            Tab(text: 'Tests${r == null ? '' : ' (${r.papers.length})'}'),
          ]),
        ),
        body: _error != null && r == null
            ? ErrorView(message: _error!, onRetry: _load)
            : r == null
                ? const LoadingView()
                : Column(children: [
                    BatchChips(batches: batchesOf(r.students, (s) => s.batchName), selected: _batch, onSelected: (b) => setState(() => _batch = b)),
                    Expanded(child: TabBarView(children: [_students(r), _tests(r)])),
                  ]),
      ),
    );
  }

  Widget _students(ClassReport r) {
    final shown = _inBatch.where((s) => matchesSearch(_q, [s.name, s.rollNo, s.admissionNo])).toList();
    return Column(children: [
      ListSearchField(controller: _search, onChanged: (v) => setState(() => _q = v), hint: 'Search student, roll no...'),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text('% is out of all test papers of the student\'s batch; a missed paper counts 0.', style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
        ),
      ),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _load,
          child: shown.isEmpty
              ? ListView(children: const [SizedBox(height: 60), EmptyState(message: 'No students match.', icon: Icons.groups_outlined)])
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                  itemCount: shown.length,
                  itemBuilder: (_, i) {
                    final s = shown[i];
                    final has = s.rank != null;
                    return Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        dense: true,
                        leading: CircleAvatar(
                          radius: 18,
                          backgroundColor: (has ? AppColors.info : AppColors.textMuted).withValues(alpha: 0.12),
                          child: Text(has ? '${s.rank}' : '-', style: TextStyle(fontWeight: FontWeight.w800, color: has ? AppColors.info : AppColors.textMuted)),
                        ),
                        title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                        subtitle: Text([
                          if (s.rollNo.isNotEmpty) 'Roll ${s.rollNo}',
                          if (s.batchName.isNotEmpty) s.batchName,
                          has ? 'given ${s.given}, missed ${s.missed}' : 'no marks yet',
                        ].join(' · ')),
                        trailing: !has
                            ? null
                            : Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                Text('${_n(s.percentage)}%', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: _pctColor(s.percentage))),
                                Text('${_n(s.obtained)}/${_n(s.outOf)}', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
                              ]),
                        onTap: () => _showStudent(r, s),
                      ),
                    );
                  },
                ),
        ),
      ),
    ]);
  }

  /// One student's marks in every paper.
  void _showStudent(ClassReport r, ReportStudent s) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        builder: (_, controller) => ListView(controller: controller, padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: [
          Text(s.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          Text(
            s.rank == null ? 'No marks entered yet' : 'Rank ${s.rank} · ${_n(s.percentage)}% · ${_n(s.obtained)}/${_n(s.outOf)} · given ${s.given} of ${s.given + s.missed}',
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          for (final p in r.papers.where((p) => s.counted.contains(p.key)))
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(_paperTitle(p), style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${_paperDate(p)} · class average ${_n(p.average)} · highest ${_n(p.highest)}'),
              trailing: _mark(s, p),
            ),
        ]),
      ),
    );
  }

  Widget _mark(ReportStudent s, ReportPaper p) {
    if (!s.marks.containsKey(p.key)) return const Text('Not entered', style: TextStyle(fontSize: 12, color: AppColors.textMuted));
    final m = s.marks[p.key];
    if (m == null) return const Text('Absent', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.danger));
    final pct = p.maxMarks > 0 ? m * 100 / p.maxMarks : 0.0;
    return Text('${_n(m)}/${p.maxMarks}', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: _pctColor(pct)));
  }

  Widget _tests(ClassReport r) {
    return RefreshIndicator(
      onRefresh: _load,
      child: r.papers.isEmpty
          ? ListView(children: const [SizedBox(height: 60), EmptyState(message: 'No marks entered for this class yet.', icon: Icons.assignment_outlined)])
          : ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
              itemCount: r.papers.length,
              itemBuilder: (_, i) {
                final p = r.papers[i];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    title: Text(_paperTitle(p), style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5)),
                    subtitle: Text('${_paperDate(p)} · out of ${p.maxMarks}\nAverage ${_n(p.average)} · highest ${_n(p.highest)} · appeared ${p.appeared}${p.absent > 0 ? ' · absent ${p.absent}' : ''}\nTopper: ${p.topper}'),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => _PaperResultScreen(paper: p, students: _inBatch.where((s) => s.counted.contains(p.key)).toList()))),
                  ),
                );
              },
            ),
    );
  }
}

/// Everybody's marks in one paper: highest first, then absent, then those without an entry.
class _PaperResultScreen extends StatelessWidget {
  const _PaperResultScreen({required this.paper, required this.students});
  final ReportPaper paper;
  final List<ReportStudent> students;

  @override
  Widget build(BuildContext context) {
    double order(ReportStudent s) => !s.marks.containsKey(paper.key) ? -2 : (s.marks[paper.key] ?? -1);
    final sorted = [...students]..sort((a, b) {
        final byMarks = order(b).compareTo(order(a));
        return byMarks != 0 ? byMarks : a.name.compareTo(b.name);
      });
    return Scaffold(
      appBar: AppBar(title: Text(_paperTitle(paper))),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 8, 12, 24), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Text('${_paperDate(paper)} · out of ${paper.maxMarks} · ${students.length} students', style: const TextStyle(color: AppColors.textSecondary)),
        ),
        for (final s in sorted)
          Card(
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              dense: true,
              title: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text([if (s.rollNo.isNotEmpty) 'Roll ${s.rollNo}', if (s.batchName.isNotEmpty) s.batchName].join(' · ')),
              trailing: !s.marks.containsKey(paper.key)
                  ? const Text('Not entered', style: TextStyle(fontSize: 12, color: AppColors.textMuted))
                  : s.marks[paper.key] == null
                      ? const Text('Absent', style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.danger))
                      : Text('${_n(s.marks[paper.key]!)}/${paper.maxMarks}',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: _pctColor(paper.maxMarks > 0 ? s.marks[paper.key]! * 100 / paper.maxMarks : 0))),
            ),
          ),
      ]),
    );
  }
}
