import 'package:flutter/material.dart';

import '../core/contact_launcher.dart';
import '../models/contact_number.dart';
import '../theme/app_theme.dart';
import 'common.dart';
import 'contact_actions.dart';

/// One chat of the queue: who it is about, their numbers and the message already filled in.
class WhatsAppItem {
  WhatsAppItem({required this.name, required this.subtitle, required this.contacts, required this.message});
  final String name, subtitle, message;
  final List<ContactNumber> contacts;
}

/// WhatsApp cannot send to many people at once from a phone, so this walks through the students one after another
/// (like the fee reminder): each tap opens the next parent's chat with the message typed - staff only presses Send.
Future<void> showWhatsAppQueue(BuildContext context, List<WhatsAppItem> items) async {
  final reachable = items.where((i) => i.contacts.isNotEmpty).toList();
  if (reachable.isEmpty) {
    showSnack(context, 'No valid phone number is saved for these students.', isError: true);
    return;
  }
  final app = await ContactActions.pickWhatsAppApp(context);
  if (app == null || !context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (_) => _QueueSheet(items: reachable, app: app, noPhone: items.length - reachable.length),
  );
}

class _QueueSheet extends StatefulWidget {
  const _QueueSheet({required this.items, required this.app, required this.noPhone});
  final List<WhatsAppItem> items;
  final WhatsAppApp app;
  final int noPhone;

  @override
  State<_QueueSheet> createState() => _QueueSheetState();
}

class _QueueSheetState extends State<_QueueSheet> {
  int _i = 0, _opened = 0;
  bool _busy = false;

  bool get _done => _i >= widget.items.length;

  Future<void> _open() async {
    if (_busy || _done) return;
    setState(() => _busy = true);
    final item = widget.items[_i];
    // father first, then mother, then the student's own number
    final ok = await ContactLauncher.whatsapp(item.contacts.first.whatsappNumber, item.message, app: widget.app);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) { _opened++; _i++; }
    });
    if (!ok) showSnack(context, 'Could not open WhatsApp. Is it installed?', isError: true);
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.items.length;
    final item = _done ? null : widget.items[_i];
    return Container(
      decoration: const BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).padding.bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(_done ? 'All done' : 'WhatsApp message ${_i + 1} of $total',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary)),
        const SizedBox(height: 8),
        LinearProgressIndicator(value: _i / total, minHeight: 6, borderRadius: BorderRadius.circular(4)),
        const SizedBox(height: 16),
        if (item == null) ...[
          const Icon(Icons.check_circle, size: 48, color: AppColors.success),
          const SizedBox(height: 8),
          Text('WhatsApp opened for $_opened of $total students.${widget.noPhone > 0 ? '\n${widget.noPhone} more have no valid phone number.' : ''}',
              textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
        ] else ...[
          Text(item.name, textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
          Text(item.subtitle, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.textSecondary)),
          Text('To ${item.contacts.first.label}: ${item.contacts.first.number}', textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          Container(
            constraints: const BoxConstraints(maxHeight: 130),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: SingleChildScrollView(child: Text(item.message, style: const TextStyle(fontSize: 12.5, height: 1.35))),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _busy ? null : _open,
            icon: const Icon(Icons.chat_rounded),
            label: const Text('Open WhatsApp & send'),
            style: FilledButton.styleFrom(backgroundColor: whatsappGreen, foregroundColor: Colors.white, minimumSize: const Size.fromHeight(50)),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: OutlinedButton(onPressed: _busy ? null : () => setState(() => _i++), child: const Text('Skip'))),
            const SizedBox(width: 10),
            Expanded(child: TextButton(onPressed: () => Navigator.pop(context), child: const Text('Stop'))),
          ]),
        ],
      ]),
    );
  }
}
