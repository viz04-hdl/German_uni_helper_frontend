import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';
import 'program_detail.dart';

// TimelineEvent is not in filter-options, so these come from the OpenAPI enum.
const _events = [
  {'value': 'opens', 'label': 'Application opens'},
  {'value': 'closes', 'label': 'Application closes'},
  {'value': 'lang_cert_due', 'label': 'Language certificate due'},
  {'value': 'enrollment', 'label': 'Enrollment'},
  {'value': 'semester_start', 'label': 'Semester start'},
];

class DeadlinesScreen extends StatelessWidget {
  const DeadlinesScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      Loader(load: Options.load, builder: (_, _, _) => const _Deadlines());
}

class _Deadlines extends StatefulWidget {
  const _Deadlines();
  @override
  State<_Deadlines> createState() => _DeadlinesState();
}

class _DeadlinesState extends State<_Deadlines> {
  int _days = 60;
  Set<String> _eventSel = {'closes'}, _domains = {};
  String? _intake;
  bool _onlySaved = false;
  Future<dynamic>? _future;

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _run([int page = 1]) {
    final body = {
      'page': page,
      'page_size': 50,
      'days_ahead': _days,
      'events': _eventSel.toList(),
      'intake': ?_intake,
      if (_domains.isNotEmpty) 'domain': _domains.toList(),
    };
    setState(() {
      _future = _onlySaved && session.loggedIn
          ? api.post('/shortlist/deadlines', body, auth: true)
          : api.post('/deadlines/upcoming', body);
    });
  }

  @override
  Widget build(BuildContext context) {
    final o = Options.programs;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Wrap(spacing: 12, runSpacing: 12, crossAxisAlignment: WrapCrossAlignment.center, children: [
        SizedBox(
          width: 160,
          child: OptionDropdown(
            label: 'Next',
            anyLabel: null,
            options: [
              for (final d in [30, 60, 90, 180, 365]) {'value': '$d', 'label': '$d days'}
            ],
            value: '$_days',
            onChanged: (v) {
              _days = int.parse(v!);
              _run();
            },
          ),
        ),
        SizedBox(
          width: 180,
          child: OptionDropdown(
            label: 'Intake',
            options: Options.list(o, 'intakes'),
            value: _intake,
            onChanged: (v) {
              _intake = v;
              _run();
            },
          ),
        ),
        ListenableBuilder(
          listenable: session,
          builder: (_, _) => session.loggedIn
              ? FilterChip(
                  label: const Text('Only my shortlist'),
                  selected: _onlySaved,
                  onSelected: (v) {
                    _onlySaved = v;
                    _run();
                  })
              : const SizedBox.shrink(),
        ),
      ]),
      const SizedBox(height: 12),
      ChipSelect(
          options: _events,
          selected: _eventSel,
          onChanged: (s) {
            _eventSel = s.isEmpty ? {'closes'} : s;
            _run();
          }),
      ExpansionTile(
        title: const Text('Domain'),
        tilePadding: EdgeInsets.zero,
        children: [
          ChipSelect(
              options: Options.list(o, 'domains'),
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
          final items = data['items'] as List;
          return Column(children: [
            Pager(data: data, onPage: _run),
            if (items.isEmpty)
              const Padding(padding: EdgeInsets.all(24), child: Text('No upcoming dates.')),
            for (final d in items) DeadlineTile(d: d),
          ]);
        },
      ),
    ]);
  }
}

const _eventLabels = {
  'opens': 'Applications open',
  'closes': 'Deadline',
  'lang_cert_due': 'Language certificate due',
  'enrollment': 'Enrollment',
  'semester_start': 'Semester starts',
};

class DeadlineTile extends StatelessWidget {
  const DeadlineTile({super.key, required this.d});
  final Map<String, dynamic> d;

  @override
  Widget build(BuildContext context) {
    final days = d['days_left'] as int;
    final color = days <= 7 ? Colors.red : (days <= 30 ? Colors.orange.shade800 : Colors.green.shade700);
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final event = _eventLabels[d['event']] ?? humanize(d['event']);
    final group = d['applicant_group'];
    return Card(
      child: InkWell(
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => ProgramDetailScreen(id: d['program_id']))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Row(children: [
            // "days left" badge
            Container(
              width: 78,
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(children: [
                Text('$days',
                    style: t.headlineSmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
                Text(days == 1 ? 'day left' : 'days left',
                    style: t.bodySmall?.copyWith(color: color, fontWeight: FontWeight.w600)),
              ]),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${d['program_name']}',
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text('${d['university']['name']}',
                    style: t.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Tag('$event · ${d['date']}', color: color),
                  Tag(intakeLabel(d['intake'])),
                  if (group != null && group != 'all') Tag('${humanize(group)} applicants'),
                  if (d['estimated'] == true || isApprox(d['provenance'])) const Approx(),
                  if (d['saved'] == true) const Tag('saved', color: Colors.indigo),
                ]),
              ]),
            ),
            if (d['program_url'] != null)
              IconButton(
                  tooltip: 'Program page',
                  icon: const Icon(Icons.open_in_new),
                  onPressed: () => openUrl(d['program_url'])),
          ]),
        ),
      ),
    );
  }
}
