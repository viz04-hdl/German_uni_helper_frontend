import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';
import 'deadlines.dart';

class ShortlistScreen extends StatelessWidget {
  const ShortlistScreen({super.key});

  @override
  Widget build(BuildContext context) => RequireLogin(
        what: 'your shortlist',
        builder: (_) => Loader(
          load: () async => await api.get('/shortlist', auth: true) as List,
          builder: (context, items, reload) => RefreshIndicator(
            onRefresh: () async => reload(),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Your shortlist',
                        style: Theme.of(context)
                            .textTheme
                            .headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(
                        '${items.length} saved ${items.length == 1 ? 'program' : 'programs'} · '
                        'turn on reminders to get deadline alerts',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ]),
                ),
                IconButton(tooltip: 'Refresh', onPressed: reload, icon: const Icon(Icons.refresh)),
              ]),
              const SizedBox(height: 12),
              if (items.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(children: [
                      Icon(Icons.bookmark_border,
                          size: 56, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 12),
                      Text('Nothing saved yet', style: Theme.of(context).textTheme.titleLarge),
                      const SizedBox(height: 4),
                      const Text('Open a program and press "Save to shortlist".',
                          textAlign: TextAlign.center),
                    ]),
                  ),
                ),
              for (final it in items) _ShortlistCard(item: it, onChanged: reload),
            ]),
          ),
        ),
      );
}

class _ShortlistCard extends StatelessWidget {
  const _ShortlistCard({required this.item, required this.onChanged});
  final Map<String, dynamic> item;
  final VoidCallback onChanged;

  String get _pid => item['program']['id'];

  Future<void> _patch(BuildContext context, Map<String, dynamic> body) async {
    try {
      await api.patch('/shortlist/$_pid', body, auth: true);
      onChanged();
    } catch (e) {
      if (context.mounted) showMsg(context, e);
    }
  }

  Future<void> _editNote(BuildContext context) async {
    final ctrl = TextEditingController(text: item['note'] ?? '');
    final note = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Note'),
        content: TextField(controller: ctrl, maxLines: 4, maxLength: 1000),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, ctrl.text), child: const Text('Save')),
        ],
      ),
    );
    if (note != null && context.mounted) {
      await _patch(context, {'note': note.trim().isEmpty ? null : note.trim()});
    }
  }

  @override
  Widget build(BuildContext context) {
    final next = item['next_deadline'] as Map<String, dynamic>?;
    return ProgramCard(
      program: item['program'],
      trailing: IconButton(
        tooltip: 'Remove',
        icon: const Icon(Icons.bookmark_remove),
        onPressed: () async {
          if (!await confirm(context, 'Remove', 'Remove this program from your shortlist?')) return;
          try {
            await api.delete('/shortlist/$_pid', auth: true);
            onChanged();
          } catch (e) {
            if (context.mounted) showMsg(context, e);
          }
        },
      ),
      extra: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SizedBox(height: 8),
        if (next != null)
          DeadlineTile(d: next)
        else
          const Text('Next deadline: not stated'),
        Row(children: [
          Expanded(
            child: Text(item['note'] == null ? 'No note' : 'Note: ${item['note']}',
                style: item['note'] == null ? const TextStyle(color: Colors.grey) : null),
          ),
          TextButton.icon(
              onPressed: () => _editNote(context),
              icon: const Icon(Icons.edit_note),
              label: const Text('Note')),
          const Text('Reminders'),
          Switch(
            value: item['reminders'] == true,
            onChanged: (v) => _patch(context, {'reminders': v}),
          ),
        ]),
        Text('Saved ${'${item['saved_at']}'.split('T').first}',
            style: TextStyle(fontSize: 12, color: Theme.of(context).hintColor)),
      ]),
    );
  }
}
