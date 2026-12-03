import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';
import 'cost.dart';
import 'eligibility.dart';
import 'universities.dart';

class ProgramDetailScreen extends StatelessWidget {
  const ProgramDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Program')),
        body: Loader(
          load: () => api.get('/programs/$id'),
          builder: (context, p, _) => _Detail(p: p as Map<String, dynamic>),
        ),
      );
}

class _Detail extends StatelessWidget {
  const _Detail({required this.p});
  final Map<String, dynamic> p;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final uni = p['university'] as Map<String, dynamic>;
    final prov = (p['field_provenance'] as Map?) ?? {};
    final reqs = (p['requirements'] as List).cast<Map<String, dynamic>>();
    final timelines = (p['timelines'] as List).cast<Map<String, dynamic>>()
      ..sort((a, b) => '${a['date']}'.compareTo('${b['date']}'));
    final exams = reqs.where((r) => r['type'] == 'exam' && r['strictness'] == 'hard').toList();
    final notes = cleanNotes(p['notes'] as String?);

    String withProv(String field, String value) =>
        isApprox(prov[field]?.toString()) && value != notStated ? '$value (approx.)' : value;

    final intakes = [
      if (p['winter_intake'] == true) 'Winter',
      if (p['summer_intake'] == true) 'Summer',
    ];

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1000),
        child: ListView(padding: const EdgeInsets.all(24), children: [
          // ---------- header ----------
          Text('${p['name']}', style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => UniversityDetailScreen(id: uni['id']))),
            child: Row(children: [
              Icon(Icons.account_balance, color: cs.primary),
              const SizedBox(width: 8),
              Flexible(
                child: Text('${uni['name']} · ${ns(uni['city'])}, ${ns(uni['state'])}',
                    style: t.titleMedium?.copyWith(color: cs.primary)),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (p['duration_sem'] != null) Tag('${p['duration_sem']} semesters'),
            Tag(feeLabel(p['tuition_per_sem']),
                color: dec(p['tuition_per_sem']) == 0 ? Colors.green.shade700 : null),
            if (p['german_requirement'] != null)
              Tag('German ${p['german_requirement']} required', color: Colors.red),
          ]),
          const SizedBox(height: 18),
          Wrap(spacing: 10, runSpacing: 10, children: [
            if (p['program_url'] != null)
              FilledButton.icon(
                  onPressed: () => openUrl(p['program_url']),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Program page')),
            if (p['portal_url'] != null)
              OutlinedButton.icon(
                  onPressed: () => openUrl(p['portal_url']),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Apply')),
            _SaveButton(programId: p['id']),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => CostScreen(programId: p['id'], title: p['name']))),
              icon: const Icon(Icons.euro),
              label: const Text('Cost estimate'),
            ),
            OutlinedButton.icon(
              onPressed: () => checkProgramEligibility(context, p['id']),
              icon: const Icon(Icons.verified_user),
              label: const Text('Check my eligibility'),
            ),
          ]),
          const SizedBox(height: 20),

          // ---------- overview (always open) ----------
          DropSection(
            title: 'Overview',
            icon: Icons.info_outline,
            initiallyExpanded: true,
            children: [
              Fact('Degree', ns(p['degree'])),
              Fact('Teaching language',
                  withProv('teaching_language', Options.label(p['teaching_language']))),
              Fact('Duration', withProv('duration_sem',
                  p['duration_sem'] == null ? notStated : '${p['duration_sem']} semesters')),
              Fact('ECTS', ns(p['total_ects'])),
              Fact('Tuition', withProv('tuition_per_sem', feeLabel(p['tuition_per_sem']))),
              Fact('Semester fee', withProv('semester_fee', eur(p['semester_fee']))),
              Fact('Intakes', intakes.isEmpty ? notStated : intakes.join(' and ')),
              Fact('Restricted admission (NC)', yesNo(p['has_nc'])),
              Fact('Apply via', humanize(p['application_route'])),
            ],
          ),

          // ---------- language ----------
          DropSection(
            title: 'Language requirements',
            icon: Icons.translate,
            summary: p['german_requirement'] != null ? 'English and German' : 'English',
            children: [
              Fact('English', reqMap(p['english_requirement'])),
              Fact('German', p['german_requirement'] == null
                  ? 'Not required'
                  : '${p['german_requirement']} required'),
            ],
          ),

          // ---------- entrance exams ----------
          DropSection(
            title: 'Entrance exams',
            icon: Icons.assignment_outlined,
            summary: exams.isEmpty && p['exam_requirement'] == null
                ? 'No mandatory exam'
                : 'Mandatory: ${{for (final e in exams) '${e['subject']}'}.join(', ').ifEmpty(examReq(p['exam_requirement']))}',
            children: [
              if (exams.isEmpty && p['exam_requirement'] == null)
                Text('No mandatory entrance exam is listed for this program.', style: t.bodyLarge),
              if (exams.isEmpty && p['exam_requirement'] != null)
                Fact('Required', examReq(p['exam_requirement'])),
              for (final e in exams)
                Fact('${e['subject']}', _examValue(e)),
            ],
          ),

          // ---------- timelines ----------
          DropSection(
            title: 'Timelines',
            icon: Icons.event,
            summary: timelines.isEmpty ? 'No dates published' : '${timelines.length} dates',
            children: [
              if (timelines.isEmpty)
                Text('No dates found. Check the program page.', style: t.bodyLarge),
              for (final tl in timelines) _TimelineRow(t: tl),
            ],
          ),

          // ---------- notes ----------
          if (notes.isNotEmpty)
            DropSection(
              title: 'Notes',
              icon: Icons.sticky_note_2_outlined,
              summary: '${notes.length} ${notes.length == 1 ? 'note' : 'notes'}',
              children: [
                for (final n in notes)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 9, right: 12),
                        child: Icon(Icons.circle, size: 7, color: cs.primary),
                      ),
                      Expanded(child: Text(n, style: t.bodyLarge)),
                    ]),
                  ),
              ],
            ),

          const SizedBox(height: 20),
          Text('Data may be incomplete. Always verify on the program page.',
              style: t.bodyMedium?.copyWith(color: Theme.of(context).hintColor)),
        ]),
      ),
    );
  }

  static String _examValue(Map<String, dynamic> r) {
    final v = [
      ?r['operator'],
      ?r['value'],
      if (r['value_max'] != null) '– ${r['value_max']}',
      ?r['unit'],
    ].join(' ');
    final parts = [
      v.isEmpty ? 'Required' : 'Minimum: $v',
      if (r['condition'] != null) '${r['condition']}',
    ];
    return parts.join(' · ');
  }
}

extension on String {
  String ifEmpty(String other) => isEmpty ? other : this;
}

/// Scraper notes look like "field: message (https://…); … (https://…)". Turn them into short readable lines:
/// drop URLs and duplicates, and humanize the field name.
List<String> cleanNotes(String? raw) {
  if (raw == null || raw.trim().isEmpty) return [];
  final seen = <String>{};
  final out = <String>[];
  for (var line in raw.split(RegExp(r'\n+|\s*\|\s*'))) {
    line = line
        .replaceAll(RegExp(r'\s*\(?https?://[^\s);]+\)?'), '')
        .replaceAll(RegExp(r'\s*;\s*(?=;|$)'), '')
        .replaceAll('->', '→')
        .trim();
    if (line.isEmpty) continue;
    final m = RegExp(r'^([a-z_]+):\s*(.*)$').firstMatch(line);
    if (m != null) {
      final field = m[1]!.replaceAll('_', ' ');
      // "sources disagree → 106.5; 106.5; 329.28" → keep distinct values only.
      final values = m[2]!.split(RegExp(r'\s*;\s*')).where((v) => v.isNotEmpty).toSet().join(', ');
      line = '${field[0].toUpperCase()}${field.substring(1)}: $values';
    }
    if (seen.add(line)) out.add(line);
  }
  return out;
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({required this.t});
  final Map<String, dynamic> t;

  static const _events = {
    'opens': ('Applications open', Icons.lock_open, Colors.green),
    'closes': ('Application deadline', Icons.alarm, Colors.red),
    'lang_cert_due': ('Language certificate due', Icons.translate, Colors.orange),
    'enrollment': ('Enrollment', Icons.how_to_reg, Colors.indigo),
    'semester_start': ('Semester starts', Icons.school, Colors.blue),
  };

  @override
  Widget build(BuildContext context) {
    final e = _events[t['event']] ??
        (humanize(t['event']), Icons.event, Theme.of(context).colorScheme.primary);
    final tt = Theme.of(context).textTheme;
    final group = t['applicant_group'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: e.$3.withValues(alpha: 0.12),
          child: Icon(e.$2, color: e.$3, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(e.$1, style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            Text(
              '${intakeLabel(t['intake'])}'
              '${group != null && group != 'all' ? ' · ${humanize(group)} applicants' : ''}',
              style: tt.bodyMedium?.copyWith(color: Theme.of(context).hintColor),
            ),
          ]),
        ),
        Text('${t['date']}', style: tt.titleMedium),
        if (isApprox(t['provenance'])) ...[const SizedBox(width: 8), const Approx()],
      ]),
    );
  }
}

class _SaveButton extends StatefulWidget {
  const _SaveButton({required this.programId});
  final String programId;
  @override
  State<_SaveButton> createState() => _SaveButtonState();
}

class _SaveButtonState extends State<_SaveButton> {
  bool _busy = false;

  Future<void> _save() async {
    if (!session.loggedIn) {
      showMsg(context, 'Sign in to save programs.');
      return;
    }
    setState(() => _busy = true);
    try {
      await api.post('/shortlist', {'program_id': widget.programId, 'reminders': true}, auth: true);
      if (mounted) showMsg(context, 'Saved to your shortlist (deadline reminders on).');
    } on ApiException catch (e) {
      if (mounted) showMsg(context, e.status == 409 ? 'Already on your shortlist.' : e);
    } catch (e) {
      if (mounted) showMsg(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
        onPressed: _busy ? null : _save,
        icon: const Icon(Icons.bookmark_add),
        label: const Text('Save to shortlist'),
      );
}
