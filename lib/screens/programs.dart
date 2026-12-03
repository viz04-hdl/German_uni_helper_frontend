import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';

class ProgramsScreen extends StatelessWidget {
  const ProgramsScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      Loader(load: Options.load, builder: (_, _, _) => const _ProgramSearch());
}

class _ProgramSearch extends StatefulWidget {
  const _ProgramSearch();
  @override
  State<_ProgramSearch> createState() => _ProgramSearchState();
}

class _ProgramSearchState extends State<_ProgramSearch> {
  final _search = TextEditingController();
  final _ielts = TextEditingController();
  final _toefl = TextEditingController();
  Set<String> _domains = {}, _langs = {}, _uniTypes = {}, _states = {};
  String? _intake, _englishLevel, _sortBy = 'name';
  String _order = 'asc';
  int? _maxDuration, _maxRank;
  bool _tuitionFree = false, _noNc = false, _noGre = false, _noGerman = false;
  Future<dynamic>? _future;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Map<String, dynamic> _body(int page) => {
        'page': page,
        'page_size': 20,
        if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(),
        if (_domains.isNotEmpty) 'domain': _domains.toList(),
        if (_langs.isNotEmpty) 'teaching_language': _langs.toList(),
        if (_uniTypes.isNotEmpty) 'university_type': _uniTypes.toList(),
        if (_states.isNotEmpty) 'state': _states.toList(),
        'intake': ?_intake,
        'english_level': ?_englishLevel,
        'max_duration_sem': ?_maxDuration,
        'max_rank': ?_maxRank,
        if (num.tryParse(_ielts.text) != null) 'ielts_score': num.parse(_ielts.text),
        if (int.tryParse(_toefl.text) != null) 'toefl_score': int.parse(_toefl.text),
        if (_tuitionFree) 'tuition_free': true,
        if (_noNc) 'has_nc': false,
        if (_noGre) 'gre_required': false,
        if (_noGerman) 'german_required': false,
        'sort_by': ?_sortBy,
        'order': _order,
      };

  void _run([int page = 1]) =>
      setState(() {
        _future = api.post('/programs/search', _body(page));
      });

  void _reset() {
    _search.clear();
    _ielts.clear();
    _toefl.clear();
    setState(() {
      _domains = {};
      _langs = {};
      _uniTypes = {};
      _states = {};
      _intake = _englishLevel = null;
      _maxDuration = _maxRank = null;
      _tuitionFree = _noNc = _noGre = _noGerman = false;
    });
    _run();
  }

  @override
  Widget build(BuildContext context) {
    final o = Options.programs;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Expanded(
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(
                hintText: 'Search programs or universities', prefixIcon: Icon(Icons.search)),
            onSubmitted: (_) => _run(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(onPressed: _run, child: const Text('Search')),
        TextButton(onPressed: _reset, child: const Text('Reset')),
      ]),
      DropSection(
        title: 'Filters',
        icon: Icons.filter_list,
        summary: _active == 0 ? 'None active' : '$_active active',
        children: [
          _group('Quick options'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _toggle('No tuition fee', _tuitionFree, (v) => _tuitionFree = v),
            _toggle('No German required', _noGerman, (v) => _noGerman = v),
            _toggle('No GRE required', _noGre, (v) => _noGre = v),
            _toggle('No NC (open admission)', _noNc, (v) => _noNc = v),
          ]),
          _group('Field of study'),
          ChipSelect(
              options: Options.list(o, 'domains'),
              selected: _domains,
              onChanged: (s) => setState(() => _domains = s)),
          _group('State'),
          ChipSelect(
              options: Options.list(o, 'states'),
              selected: _states,
              onChanged: (s) => setState(() => _states = s)),
          _group('University type'),
          ChipSelect(
              options: Options.list(o, 'university_types'),
              selected: _uniTypes,
              onChanged: (s) => setState(() => _uniTypes = s)),
          const SizedBox(height: 12),
          SizedBox(
            width: 220,
            child: OptionDropdown(
              label: 'Max world rank',
              options: [
                for (final r in (Options.universities?['rank_presets'] as List? ?? []))
                  {'value': '$r', 'label': 'Top $r'}
              ],
              value: _maxRank?.toString(),
              onChanged: (v) => setState(() => _maxRank = v == null ? null : int.parse(v)),
            ),
          ),
          _group('Program'),
          ChipSelect(
              options: Options.list(o, 'teaching_languages'),
              selected: _langs,
              onChanged: (s) => setState(() => _langs = s)),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [
            SizedBox(
              width: 220,
              child: OptionDropdown(
                  label: 'Intake',
                  options: Options.list(o, 'intakes'),
                  value: _intake,
                  onChanged: (v) => setState(() => _intake = v)),
            ),
            SizedBox(
              width: 220,
              child: OptionDropdown(
                label: 'Max duration',
                options: [
                  for (final n in [2, 3, 4]) {'value': '$n', 'label': '$n semesters'}
                ],
                value: _maxDuration?.toString(),
                onChanged: (v) => setState(() => _maxDuration = v == null ? null : int.parse(v)),
              ),
            ),
          ]),
          _group('Your scores (shows programs you meet)'),
          Wrap(spacing: 12, runSpacing: 12, children: [
            SizedBox(
              width: 220,
              child: OptionDropdown(
                  label: 'English level',
                  options: Options.list(o, 'english_levels'),
                  value: _englishLevel,
                  onChanged: (v) => setState(() => _englishLevel = v)),
            ),
            SizedBox(
              width: 160,
              child: TextField(
                  controller: _ielts,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'IELTS', hintText: 'e.g. 6.5')),
            ),
            SizedBox(
              width: 160,
              child: TextField(
                  controller: _toefl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(labelText: 'TOEFL iBT', hintText: 'e.g. 90')),
            ),
          ]),
          const SizedBox(height: 20),
          Wrap(spacing: 12, runSpacing: 8, children: [
            FilledButton.icon(
                onPressed: _run, icon: const Icon(Icons.check), label: const Text('Apply filters')),
            if (_active > 0)
              OutlinedButton.icon(
                  onPressed: _reset, icon: const Icon(Icons.clear), label: const Text('Clear all')),
          ]),
        ],
      ),
      Row(children: [
        SizedBox(
          width: 200,
          child: OptionDropdown(
            label: 'Sort by',
            anyLabel: null,
            options: Options.list(o, 'sort_by'),
            value: _sortBy,
            onChanged: (v) {
              _sortBy = v;
              _run();
            },
          ),
        ),
        IconButton(
          tooltip: _order == 'asc' ? 'Ascending' : 'Descending',
          icon: Icon(_order == 'asc' ? Icons.arrow_upward : Icons.arrow_downward),
          onPressed: () {
            _order = _order == 'asc' ? 'desc' : 'asc';
            _run();
          },
        ),
      ]),
      const SizedBox(height: 8),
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
              const Padding(padding: EdgeInsets.all(24), child: Text('No programs match.')),
            for (final p in items) ProgramCard(program: p),
            if (items.isNotEmpty) Pager(data: data, onPage: _run),
          ]);
        },
      ),
    ]);
  }

  /// How many filters are set, for the "N active" summary.
  int get _active => [
        _domains.isNotEmpty,
        _langs.isNotEmpty,
        _uniTypes.isNotEmpty,
        _states.isNotEmpty,
        _intake != null,
        _englishLevel != null,
        _maxDuration != null,
        _maxRank != null,
        num.tryParse(_ielts.text) != null,
        int.tryParse(_toefl.text) != null,
        _tuitionFree,
        _noNc,
        _noGre,
        _noGerman,
      ].where((x) => x).length;

  Widget _group(String title) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 10),
        child: Text(title,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.primary)),
      );

  Widget _toggle(String label, bool v, void Function(bool) set) => FilterChip(
        label: Text(label),
        selected: v,
        onSelected: (x) => setState(() => set(x)),
      );
}
