import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/contact_launcher.dart';
import '../../models/contact_number.dart';
import '../../models/message_template.dart';
import '../../services/message_template_service.dart';
import '../../services/study_followup_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/app_dropdown.dart';
import '../../widgets/common.dart';
import '../../widgets/contact_actions.dart';
import '../../widgets/whatsapp_queue.dart';

/// Oral test message to one student's parents or to many: a Common message (a saved "Oral Test" template, as the fee
/// reminder) or a Manual one typed here; sent as an app notification or on WhatsApp.
Future<void> showOralMessageSheet(BuildContext context, List<StudyBatchStudent> students) async {
  if (students.isEmpty) {
    showSnack(context, 'Choose at least one student.', isError: true);
    return;
  }
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _OralMessageSheet(students: students),
  );
}

class _OralMessageSheet extends StatefulWidget {
  const _OralMessageSheet({required this.students});
  final List<StudyBatchStudent> students;
  @override
  State<_OralMessageSheet> createState() => _OralMessageSheetState();
}

class _OralMessageSheetState extends State<_OralMessageSheet> {
  static const _fillIns = ['{student}', '{class}', '{date}', '{subject}', '{topic}', '{result}', '{marks}', '{school}'];

  final _manual = TextEditingController();
  final _subject = TextEditingController();
  final _topic = TextEditingController();
  bool _isManual = false, _busy = false;
  List<MessageTemplate>? _templates;
  MessageTemplate? _template;

  @override
  void initState() {
    super.initState();
    MessageTemplateService().forCategory('OralTest').then((t) {
      if (mounted) setState(() { _templates = t; _template = t.first; });
    });
  }

  @override
  void dispose() {
    _manual.dispose();
    _subject.dispose();
    _topic.dispose();
    super.dispose();
  }

  String get _body => _isManual ? _manual.text.trim() : (_template?.body ?? '');

  /// The message of one student: subject / topic typed here win, otherwise those of the student's newest oral test.
  String _messageFor(StudyBatchStudent s) {
    final o = s.lastOral;
    String pick(String typed, String? saved) => typed.trim().isNotEmpty ? typed.trim() : (saved == null || saved.isEmpty ? '-' : saved);
    final vars = ContactActions.baseVars(student: s.name, className: s.className, medium: s.sectionName, extra: {
      'subject': pick(_subject.text, o?.subject),
      'topic': pick(_topic.text, o?.topic),
      'result': o?.result ?? '-',
      'marks': (o?.score.isNotEmpty ?? false) ? o!.score : '-',
    });
    return MessageTemplate(templateId: 0, category: 'OralTest', title: '', body: _body).render(vars);
  }

  bool _check() {
    if (_body.isEmpty) {
      showSnack(context, _isManual ? 'Write the message.' : 'Choose the message.', isError: true);
      return false;
    }
    if (widget.students.any((s) => _messageFor(s).length > 1000)) {
      showSnack(context, 'The message can be at most 1000 characters.', isError: true);
      return false;
    }
    return true;
  }

  Future<void> _sendApp() async {
    if (!_check()) return;
    final n = widget.students.length;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Send app notification?'),
        content: Text('The parents of $n student${n == 1 ? '' : 's'} will get this message in the RK Classes app.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Send')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final sent = await StudyFollowupService().sendMessages({for (final s in widget.students) s.studentId: _messageFor(s)});
      if (!mounted) return;
      showSnack(context, 'Message sent to $sent parent${sent == 1 ? '' : 's'}.');
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, e.message, isError: true);
      }
    }
  }

  Future<void> _sendWhatsApp() async {
    if (!_check()) return;
    List<ContactNumber> contacts(StudyBatchStudent s) => buildContacts(father: s.fatherPhone, mother: s.motherPhone, student: s.phone);
    if (widget.students.length == 1) {
      final s = widget.students.first;
      final contact = await ContactActions.pickContact(context, s.name, contacts(s), 'WhatsApp');
      if (contact == null || !mounted) return;
      final app = await ContactActions.pickWhatsAppApp(context);
      if (app == null || !mounted) return;
      final ok = await ContactLauncher.whatsapp(contact.whatsappNumber, _messageFor(s), app: app);
      if (!ok && mounted) showSnack(context, 'Could not open WhatsApp. Is it installed?', isError: true);
      return;
    }
    await showWhatsAppQueue(context, [
      for (final s in widget.students)
        WhatsAppItem(name: s.name, subtitle: [s.className, s.sectionName, s.batchName].where((e) => e.isNotEmpty).join(' · '), contacts: contacts(s), message: _messageFor(s)),
    ]);
  }

  void _insert(String p) {
    final sel = _manual.selection;
    final at = sel.isValid ? sel.start : _manual.text.length;
    setState(() => _manual.value = TextEditingValue(
          text: _manual.text.replaceRange(at, sel.isValid ? sel.end : at, p),
          selection: TextSelection.collapsed(offset: at + p.length),
        ));
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.students.length;
    final body = _body;
    final usesSubject = body.contains('{subject}'), usesTopic = body.contains('{topic}');
    final noOral = (body.contains('{result}') || body.contains('{marks}')) ? widget.students.where((s) => s.lastOral == null).length : 0;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 14, 16, 16 + sheetBottomInset(context)),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('Oral test message', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
          Text(n == 1 ? widget.students.first.name : '$n students', style: const TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, icon: Icon(Icons.library_books_outlined), label: Text('Common message')),
              ButtonSegment(value: true, icon: Icon(Icons.edit_outlined), label: Text('Manual message')),
            ],
            selected: {_isManual},
            onSelectionChanged: (v) => setState(() => _isManual = v.first),
          ),
          const SizedBox(height: 12),
          if (_isManual) ...[
            TextField(
              controller: _manual,
              minLines: 4,
              maxLines: 7,
              maxLength: 900,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Your message', alignLabelWithHint: true, hintText: 'Dear Parent, ...'),
            ),
            Wrap(spacing: 6, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Text('Insert:', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              for (final p in _fillIns) ActionChip(label: Text(p, style: const TextStyle(fontSize: 12)), visualDensity: VisualDensity.compact, onPressed: () => _insert(p)),
            ]),
          ] else if (_templates == null)
            const Padding(padding: EdgeInsets.all(20), child: LoadingView())
          else
            AppDropdown<MessageTemplate>(
              isExpanded: true,
              initialValue: _template,
              decoration: const InputDecoration(labelText: 'Message (from Masters → Templates)'),
              items: [for (final t in _templates!) DropdownMenuItem(value: t, child: Text(t.title))],
              onChanged: (v) => setState(() => _template = v ?? _template),
            ),
          if (usesSubject || usesTopic) ...[
            const SizedBox(height: 10),
            Row(children: [
              if (usesSubject) Expanded(child: TextField(controller: _subject, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Subject (optional)'))),
              if (usesSubject && usesTopic) const SizedBox(width: 10),
              if (usesTopic) Expanded(child: TextField(controller: _topic, onChanged: (_) => setState(() {}), decoration: const InputDecoration(labelText: 'Topic (optional)'))),
            ]),
          ],
          if (body.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(n == 1 ? 'Preview' : 'Preview (${widget.students.first.name})', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
              child: Text(_messageFor(widget.students.first), style: const TextStyle(fontSize: 13, height: 1.35)),
            ),
          ],
          if (noOral > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('$noOral student${noOral == 1 ? ' has' : 's have'} no oral test saved, so result / marks show "-".',
                  style: const TextStyle(fontSize: 12, color: AppColors.warning)),
            ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _sendApp,
            icon: const Icon(Icons.notifications_active_outlined),
            label: const Text('Send app notification'),
            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _busy ? null : _sendWhatsApp,
            icon: const Icon(Icons.chat_rounded),
            label: Text(n == 1 ? 'Send on WhatsApp' : 'WhatsApp, one after another'),
            style: FilledButton.styleFrom(backgroundColor: whatsappGreen, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(48)),
          ),
        ]),
      ),
    );
  }
}
