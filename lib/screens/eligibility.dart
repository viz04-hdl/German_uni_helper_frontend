import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';

const verdictLabels = {
  'eligible': 'Eligible',
  'check_manually': 'Check manually',
  'not_eligible': 'Not eligible',
};

Color verdictColor(String? v) => switch (v) {
      'eligible' => Colors.green,
      'check_manually' => Colors.orange,
      _ => Colors.red,
    };

/// Every program checked against one saved profile.
class EligibilityScreen extends StatelessWidget {
  const EligibilityScreen({super.key});
  @override
  Widget build(BuildContext context) => RequireLogin(
        what: 'profile-based eligibility',
        builder: (_) => Loader(
          load: () async {
            await Options.load();
            return await api.get('/profiles', auth: true) as List;
          },
          builder: (context, profiles, reload) => profiles.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text('Create a profile on the Profiles page first.'),
                    TextButton(onPressed: reload, child: const Text('Reload')),
                  ]),
                )
              : _Eligibility(profiles: profiles.cast<Map<String, dynamic>>(), reloadProfiles: reload),
        ),
      );
}

class _Eligibility extends StatefulWidget {
  const _Eligibility({required this.profiles, required this.reloadProfiles});
  final List<Map<String, dynamic>> profiles;
  final VoidCallback reloadProfiles;
  @override
  State<_Eligibility> createState() => _EligibilityState();
}

class _EligibilityState extends State<_Eligibility> {
  late String _profileId = widget.profiles.first['id'];
  String? _verdict; // null = all
  final _search = TextEditingController();
  Set<String> _domains = {};
  Future<dynamic>? _future;

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _run([int page = 1]) => setState(() {
        _future = api.post(
            '/eligibility/search',
            {
              'profile_id': _profileId,
              'page': page,
              'page_size': 20,
              if (_verdict != null) 'verdict': [_verdict],
              if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(),
              if (_domains.isNotEmpty) 'domain': _domains.toList(),
            },
            auth: true);
      });

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(
          width: 240,
          child: OptionDropdown(
            label: 'Profile',
            anyLabel: null,
            options: [for (final p in widget.profiles) {'value': p['id'], 'label': p['name']}],
            value: _profileId,
            onChanged: (v) {
              _profileId = v!;
              _run();
            },
          ),
        ),
        SizedBox(
          width: 300,
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(
                hintText: 'Search', isDense: true, prefixIcon: Icon(Icons.search)),
            onSubmitted: (_) => _run(),
          ),
        ),
        IconButton(
            tooltip: 'Reload profiles', onPressed: widget.reloadProfiles, icon: const Icon(Icons.refresh)),
      ]),
      ExpansionTile(
        title: Text('Domains${_domains.isEmpty ? '' : ' (${_domains.length})'}'),
        tilePadding: EdgeInsets.zero,
        children: [
          ChipSelect(
              options: Options.list(Options.programs, 'domains'),
              selected: _domains,
              onChanged: (s) {
                _domains = s;
                _run();
              }),
        ],
      ),
      FutureBuilder(
        future: _future,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const SkeletonList();
          }
          if (s.hasError) return ErrorBox(error: s.error!, onRetry: _run);
          final data = s.data as Map<String, dynamic>;
          final counts = (data['verdict_counts'] as Map?) ?? {};
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Your grade on the German scale: ${ns(data['converted_grade'])} (1.0 best, 4.0 pass)'),
            const SizedBox(height: 8),
            Wrap(spacing: 6, children: [
              ChoiceChip(
                label: const Text('All'),
                selected: _verdict == null,
                onSelected: (_) {
                  _verdict = null;
                  _run();
                },
              ),
              for (final v in verdictLabels.keys)
                ChoiceChip(
                  label: Text('${verdictLabels[v]} (${counts[v] ?? 0})'),
                  selected: _verdict == v,
                  onSelected: (_) {
                    _verdict = v;
                    _run();
                  },
                ),
            ]),
            Pager(data: data, onPage: _run),
            for (final r in data['items'] as List)
              ProgramCard(
                program: r['program'],
                trailing: Tag(verdictLabels[r['verdict']] ?? '${r['verdict']}',
                    color: verdictColor(r['verdict'])),
                extra: ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Checks'),
                  children: [ChecksList(checks: (r['checks'] as List).cast())],
                ),
              ),
          ]);
        },
      ),
    ]);
  }
}

class ChecksList extends StatelessWidget {
  const ChecksList({super.key, required this.checks});
  final List<Map<String, dynamic>> checks;

  static (IconData, Color) _icon(String? s) => switch (s) {
        'met' => (Icons.check_circle, Colors.green),
        'not_met' => (Icons.cancel, Colors.red),
        'missing' => (Icons.remove_circle_outline, Colors.orange),
        _ => (Icons.help_outline, Colors.grey),
      };

  @override
  Widget build(BuildContext context) => Column(children: [
        for (final c in checks)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: Icon(_icon(c['status']).$1, color: _icon(c['status']).$2),
            title: Row(children: [
              Flexible(child: Text('${c['title']}')),
              if (c['blocking'] == true) ...[
                const SizedBox(width: 6),
                const Tag('blocking', color: Colors.red),
              ],
            ]),
            subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Status: ${humanize(c['status'])}'
                  '${c['yours'] != null ? ' · yours: ${c['yours']}' : ''}'),
              if (c['note'] != null) Text('${c['note']}'),
              for (final a in (c['alternatives'] as List? ?? []))
                Row(children: [
                  Icon(_icon(a['status']).$1, color: _icon(a['status']).$2, size: 14),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text('${a['requirement']}'
                        '${a['yours'] != null ? ' (yours: ${a['yours']})' : ''}'
                        '${a['condition'] != null ? ' · ${a['condition']}' : ''}'
                        '${a['note'] != null ? ' · ${a['note']}' : ''}'),
                  ),
                  if (isApprox(a['provenance'])) const Approx(),
                  if (a['source_url'] != null)
                    IconButton(
                        iconSize: 16,
                        icon: const Icon(Icons.link),
                        onPressed: () => openUrl(a['source_url'])),
                ]),
            ]),
          ),
      ]);
}

/// From a program page: pick a profile, then show the detailed check in a dialog.
Future<void> checkProgramEligibility(BuildContext context, String programId) async {
  if (!session.loggedIn) {
    showMsg(context, 'Sign in and create a profile to check eligibility.');
    return;
  }
  try {
    final profiles = (await api.get('/profiles', auth: true) as List).cast<Map<String, dynamic>>();
    if (!context.mounted) return;
    if (profiles.isEmpty) {
      showMsg(context, 'Create a profile on the Profiles page first.');
      return;
    }
    final profileId = profiles.length == 1
        ? profiles.first['id'] as String
        : await showDialog<String>(
            context: context,
            builder: (c) => SimpleDialog(
              title: const Text('Which profile?'),
              children: [
                for (final p in profiles)
                  SimpleDialogOption(
                      onPressed: () => Navigator.pop(c, p['id']), child: Text('${p['name']}')),
              ],
            ),
          );
    if (profileId == null || !context.mounted) return;
    final r = await api.post('/eligibility/programs/$programId', {'profile_id': profileId}, auth: true);
    if (!context.mounted) return;
    await showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: Row(children: [
          const Text('Eligibility: '),
          Tag(verdictLabels[r['verdict']] ?? '${r['verdict']}', color: verdictColor(r['verdict'])),
        ]),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(child: ChecksList(checks: (r['checks'] as List).cast())),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Close'))],
      ),
    );
  } catch (e) {
    if (context.mounted) showMsg(context, e);
  }
}
