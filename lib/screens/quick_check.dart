import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';

/// `POST /programs/eligible-for`: eligibility from scores alone, no login.
class QuickCheckScreen extends StatelessWidget {
  const QuickCheckScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      Loader(load: Options.load, builder: (_, _, _) => const _QuickCheck());
}

class _QuickCheck extends StatefulWidget {
  const _QuickCheck();
  @override
  State<_QuickCheck> createState() => _QuickCheckState();
}

class _QuickCheckState extends State<_QuickCheck> {
  // field -> (label, isInteger)
  static const _fields = {
    'ielts_score': ('IELTS', false),
    'toefl_score': ('TOEFL iBT', true),
    'pte_score': ('PTE', false),
    'gre_verbal': ('GRE Verbal', true),
    'gre_quant': ('GRE Quant', true),
    'gre_awa': ('GRE AWA', false),
    'gate_score': ('GATE score', true),
    'gmat_score': ('GMAT', true),
  };
  final _ctrl = {for (final k in _fields.keys) k: TextEditingController()};
  String? _english, _german;
  Set<String> _domains = {};
  bool _includeUnstated = true;
  Future<dynamic>? _future;

  void _run([int page = 1]) {
    final body = <String, dynamic>{
      'page': page,
      'page_size': 20,
      'include_unstated': _includeUnstated,
      'english_level': ?_english,
      'german_level': ?_german,
      if (_domains.isNotEmpty) 'domain': _domains.toList(),
    };
    _fields.forEach((k, f) {
      final t = _ctrl[k]!.text.trim();
      if (t.isEmpty) return;
      final n = f.$2 ? int.tryParse(t) : num.tryParse(t);
      if (n != null) body[k] = n;
    });
    setState(() {
      _future = api.post('/programs/eligible-for', body);
    });
  }

  @override
  Widget build(BuildContext context) {
    final levels = Options.list(Options.programs, 'english_levels');
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    Widget group(String title, IconData icon, List<Widget> fields) => Padding(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Icon(icon, color: cs.primary),
              const SizedBox(width: 8),
              Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 12, runSpacing: 12, children: fields),
          ]),
        );
    Widget score(String key) => SizedBox(
          width: 170,
          child: TextField(
            controller: _ctrl[key],
            decoration: InputDecoration(labelText: _fields[key]!.$1),
            keyboardType: TextInputType.number,
            onSubmitted: (_) => _run(),
          ),
        );
    Widget level(String label, String? value, ValueChanged<String?> set) => SizedBox(
          width: 200,
          child: OptionDropdown(
              label: label, anyLabel: '—', options: levels, value: value, onChanged: set),
        );
    return ListView(padding: const EdgeInsets.all(16), children: [
      Text('Which programs can I get into?',
          style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 4),
      Text('Enter only the scores you have. No account needed.',
          style: t.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            group('English', Icons.translate, [
              score('ielts_score'),
              score('toefl_score'),
              score('pte_score'),
              level('English level', _english, (v) => setState(() => _english = v)),
            ]),
            group('Entrance exams', Icons.assignment_outlined, [
              score('gre_verbal'),
              score('gre_quant'),
              score('gre_awa'),
              score('gate_score'),
              score('gmat_score'),
            ]),
            group('German', Icons.flag_outlined, [
              level('German level', _german, (v) => setState(() => _german = v)),
            ]),
          ]),
        ),
      ),
      DropSection(
        title: 'Field of study',
        icon: Icons.category_outlined,
        summary: _domains.isEmpty ? 'All fields' : '${_domains.length} selected',
        children: [
          ChipSelect(
              options: Options.list(Options.programs, 'domains'),
              selected: _domains,
              onChanged: (s) => setState(() => _domains = s)),
        ],
      ),
      SwitchListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: const Text('Also show programs where something must be checked manually'),
        value: _includeUnstated,
        onChanged: (v) => setState(() => _includeUnstated = v),
      ),
      const SizedBox(height: 8),
      Align(
        alignment: Alignment.centerLeft,
        child: FilledButton.icon(
            onPressed: _run, icon: const Icon(Icons.search), label: const Text('Find programs')),
      ),
      const SizedBox(height: 16),
      if (_future != null)
        FutureBuilder(
          future: _future,
          builder: (context, s) {
            if (s.connectionState != ConnectionState.done) {
              return const SkeletonList();
            }
            if (s.hasError) return ErrorBox(error: s.error!, onRetry: _run);
            final data = s.data as Map<String, dynamic>;
            return Column(children: [
              Pager(data: data, onPage: _run),
              for (final item in data['items'] as List)
                ProgramCard(
                  program: item['program'],
                  extra: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      for (final m in item['met'] as List)
                        Row(children: [
                          const Icon(Icons.check_circle, color: Colors.green, size: 16),
                          const SizedBox(width: 6),
                          Expanded(child: Text('$m')),
                        ]),
                      for (final m in (item['to_check'] as List? ?? []))
                        Row(children: [
                          const Icon(Icons.help, color: Colors.orange, size: 16),
                          const SizedBox(width: 6),
                          Expanded(child: Text('$m')), // backend text already says to check the program page
                        ]),
                    ]),
                  ),
                ),
            ]);
          },
        ),
    ]);
  }
}
