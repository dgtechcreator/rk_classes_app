import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../models/student.dart';
import '../../services/staff_dashboard_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/excel_download.dart';
import '../students/student_detail_screen.dart';
import 'receipt_screen.dart';

/// Month-wise fee collection. Opens on the current month (the set the "Fees This Month" dashboard card adds up:
/// payment date in the month, deleted receipts excluded); other months are picked from the bar on top.
/// The summary can be tapped to filter the list by payment mode or class.
class FeesThisMonthScreen extends StatefulWidget {
  const FeesThisMonthScreen({super.key});

  @override
  State<FeesThisMonthScreen> createState() => _FeesThisMonthScreenState();
}

class _FeesThisMonthScreenState extends State<FeesThisMonthScreen> {
  final _service = StaffDashboardService();
  final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  bool _loading = true;
  String? _error;
  List<FeePayment> _payments = [];
  final _search = TextEditingController();
  String _q = '';
  late DateTime _month = _thisMonth;
  String? _mode, _class;
  int _request = 0;

  DateTime get _thisMonth => DateTime(DateTime.now().year, DateTime.now().month);

  String _classOf(FeePayment p) => (p.className ?? '').trim().isEmpty ? 'No class' : p.className!.trim();

  String _modeOf(FeePayment p) => p.paymentMode.trim().isEmpty ? 'Other' : p.paymentMode.trim();

  bool get _filtered => _mode != null || _class != null || _q.trim().isNotEmpty;

  List<FeePayment> get _shown => _payments
      .where((p) =>
          (_mode == null || _modeOf(p) == _mode) &&
          (_class == null || _classOf(p) == _class) &&
          matchesSearch(_q, [p.studentName, p.receiptNo, p.admissionNo, p.paymentMode]))
      .toList();

  double _sum(Iterable<FeePayment> list) => list.fold(0, (a, p) => a + p.netAmount);

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() { _loading = true; _error = null; });
    try {
      final payments = await _service.getFeesOfMonth(_month);
      // A slower answer for a month that is no longer selected is dropped.
      if (!mounted || request != _request) return;
      setState(() {
        _payments = payments;
        if (!payments.any((p) => _modeOf(p) == _mode)) _mode = null;
        if (!payments.any((p) => _classOf(p) == _class)) _class = null;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (mounted && request == _request) setState(() { _error = e.message; _loading = false; });
    }
  }

  void _setMonth(DateTime month) {
    _month = DateTime(month.year, month.month);
    _mode = null;
    _class = null;
    _load();
  }

  /// The last 24 months to jump to directly.
  Future<void> _pickMonth() async {
    final picked = await showModalBottomSheet<DateTime>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (var i = 0; i < 24; i++)
              Builder(builder: (_) {
                final m = DateTime(_thisMonth.year, _thisMonth.month - i);
                return ListTile(
                  dense: true,
                  title: Text(DateFormat('MMMM yyyy').format(m)),
                  trailing: m == _month ? const Icon(Icons.check, color: AppColors.primary) : null,
                  onTap: () => Navigator.pop(ctx, m),
                );
              }),
          ],
        ),
      ),
    );
    if (picked != null && mounted) _setMonth(picked);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fees Summary'), actions: [
        ExcelButton(
          path: '/api/exports/month-fees',
          query: () => {'year': _month.year, 'month': _month.month, 'mode': _mode, 'className': _class, 'q': _q},
        ),
      ]),
      body: Column(children: [
        _monthBar(),
        Expanded(
          child: _loading
              ? const LoadingView()
              : _error != null
                  ? ErrorView(message: _error!, onRetry: _load)
                  : _body(),
        ),
      ]),
    );
  }

  Widget _monthBar() {
    final last = DateTime(_thisMonth.year, _thisMonth.month - 1);
    Widget chip(String text, DateTime m) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: ChoiceChip(label: Text(text), selected: _month == m, onSelected: (_) => _setMonth(m)),
        );
    return Container(
      color: AppColors.surface,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Column(children: [
        Row(children: [
          IconButton(
            icon: const Icon(Icons.chevron_left_rounded),
            tooltip: 'Previous month',
            onPressed: () => _setMonth(DateTime(_month.year, _month.month - 1)),
          ),
          Expanded(
            child: InkWell(
              onTap: _pickMonth,
              borderRadius: BorderRadius.circular(AppRadius.md),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.calendar_month_outlined, size: 18, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Flexible(child: Text(DateFormat('MMMM yyyy').format(_month), overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15))),
                  const Icon(Icons.arrow_drop_down),
                ]),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.chevron_right_rounded),
            tooltip: 'Next month',
            onPressed: _month.isBefore(_thisMonth) ? () => _setMonth(DateTime(_month.year, _month.month + 1)) : null,
          ),
        ]),
        Wrap(alignment: WrapAlignment.center, children: [chip('This month', _thisMonth), chip('Last month', last)]),
      ]),
    );
  }

  Widget _body() {
    if (_payments.isEmpty) {
      return EmptyState(message: 'No payments received in ${DateFormat('MMMM yyyy').format(_month)}.', icon: Icons.payments_outlined);
    }
    final shown = _shown;
    return Column(children: [
      ListSearchField(controller: _search, onChanged: (v) => setState(() => _q = v), hint: 'Search student, receipt no, mode...'),
      Expanded(
        child: RefreshIndicator(
          onRefresh: _load,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
            itemCount: shown.length + 1,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (_, i) => i == 0 ? _summary(shown) : _row(shown[i - 1]),
          ),
        ),
      ),
    ]);
  }

  /// Month total with the payment-mode and class break-up; [shown] is what the filters leave in the list.
  Widget _summary(List<FeePayment> shown) {
    final discount = _payments.fold<double>(0, (a, p) => a + p.discount);
    final modes = _group(_modeOf)..sort((a, b) => b.total.compareTo(a.total));
    // 5th, 6th ... 10th, 11th in class order, not alphabetical.
    int classNo(String name) => int.tryParse(RegExp(r'\d+').firstMatch(name)?.group(0) ?? '') ?? 999;
    final classes = _group(_classOf)
      ..sort((a, b) {
        final byNo = classNo(a.name).compareTo(classNo(b.name));
        return byNo != 0 ? byNo : a.name.compareTo(b.name);
      });
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(color: AppColors.successSoft, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.trending_up, color: AppColors.success),
            const SizedBox(width: 10),
            Expanded(
              child: Text('${_payments.length} payment${_payments.length == 1 ? '' : 's'} received', style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.textSecondary)),
            ),
            Text(_money.format(_sum(_payments)), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.success)),
          ]),
          if (discount > 0) ...[
            const SizedBox(height: 4),
            Text('Discount given: ${_money.format(discount)}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ]),
      ),
      _breakUp('By payment mode', modes, _mode, (v) => setState(() => _mode = v)),
      _breakUp('By class', classes, _class, (v) => setState(() => _class = v)),
      if (_filtered)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(children: [
            Expanded(child: Text('Showing ${shown.length} · ${_money.format(_sum(shown))}', style: const TextStyle(fontWeight: FontWeight.w700))),
            TextButton(
              onPressed: () => setState(() { _mode = null; _class = null; _q = ''; _search.clear(); }),
              child: const Text('Clear filter'),
            ),
          ]),
        ),
    ]);
  }

  List<({String name, int count, double total})> _group(String Function(FeePayment) key) {
    final map = <String, List<FeePayment>>{};
    for (final p in _payments) {
      map.putIfAbsent(key(p), () => []).add(p);
    }
    return [for (final e in map.entries) (name: e.key, count: e.value.length, total: _sum(e.value))];
  }

  Widget _breakUp(String title, List<({String name, int count, double total})> groups, String? selected, ValueChanged<String?> onSelect) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final g in groups)
            FilterChip(
              label: Text('${g.name}: ${_money.format(g.total)} (${g.count})', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
              selected: selected == g.name,
              showCheckmark: false,
              visualDensity: VisualDensity.compact,
              onSelected: (on) => onSelect(on ? g.name : null),
            ),
        ]),
      ]),
    );
  }

  Widget _row(FeePayment p) {
    final sub = [
      if (p.className != null && p.className!.trim().isNotEmpty) p.className!.trim(),
      DateFormat('dd MMM').format(p.paymentDate),
      p.paymentMode,
    ].join(' · ');
    return Card(
      margin: EdgeInsets.zero,
      child: ListTile(
        dense: true,
        onTap: p.studentId == null
            ? null
            : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => StudentDetailScreen(studentId: p.studentId!))),
        title: Text(p.studentName ?? 'Student', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(sub, style: const TextStyle(fontSize: 12)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_money.format(p.netAmount), style: const TextStyle(fontWeight: FontWeight.w800)),
            IconButton(
              tooltip: 'Receipt',
              visualDensity: VisualDensity.compact,
              icon: const Icon(Icons.receipt_long_outlined, color: AppColors.info),
              onPressed: () async { if (await ReceiptScreen.open(context, p) && mounted) _load(); },
            ),
          ],
        ),
      ),
    );
  }
}
