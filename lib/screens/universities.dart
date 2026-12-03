import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';

class UniversitiesScreen extends StatelessWidget {
  const UniversitiesScreen({super.key});
  @override
  Widget build(BuildContext context) =>
      Loader(load: Options.load, builder: (_, _, _) => const _UniSearch());
}

class _UniSearch extends StatefulWidget {
  const _UniSearch();
  @override
  State<_UniSearch> createState() => _UniSearchState();
}

class _UniSearchState extends State<_UniSearch> {
  final _search = TextEditingController();
  Set<String> _states = {}, _types = {};
  String? _city, _sortBy = 'name';
  int? _maxRank;
  String _order = 'asc';
  Future<dynamic>? _future;

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _run([int page = 1]) => setState(() {
        _future = api.post('/universities/search', {
          'page': page,
          'page_size': 20,
          if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(),
          'city': ?_city,
          if (_states.isNotEmpty) 'state': _states.toList(),
          if (_types.isNotEmpty) 'type': _types.toList(),
          'max_rank': ?_maxRank,
          'sort_by': ?_sortBy,
          'order': _order,
        });
      });

  @override
  Widget build(BuildContext context) {
    final o = Options.universities;
    return ListView(padding: const EdgeInsets.all(16), children: [
      Row(children: [
        Expanded(
          child: TextField(
            controller: _search,
            decoration: const InputDecoration(
                hintText: 'Search universities', prefixIcon: Icon(Icons.search)),
            onSubmitted: (_) => _run(),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(onPressed: _run, child: const Text('Search')),
      ]),
      ExpansionTile(
        title: const Text('Filters'),
        tilePadding: EdgeInsets.zero,
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        childrenPadding: const EdgeInsets.only(bottom: 12),
        children: [
          const Text('Type'),
          ChipSelect(
              options: Options.list(o, 'types'),
              selected: _types,
              onChanged: (s) => setState(() => _types = s)),
          const SizedBox(height: 12),
          const Text('State'),
          ChipSelect(
              options: Options.list(o, 'states'),
              selected: _states,
              onChanged: (s) => setState(() => _states = s)),
          const SizedBox(height: 12),
          Wrap(spacing: 12, runSpacing: 12, children: [
            SizedBox(
              width: 220,
              child: OptionDropdown(
                label: 'City',
                options: [
                  for (final c in (o?['cities'] as List? ?? [])) {'value': '$c', 'label': '$c'}
                ],
                value: _city,
                onChanged: (v) => setState(() => _city = v),
              ),
            ),
            SizedBox(
              width: 180,
              child: OptionDropdown(
                label: 'Max global rank',
                options: [
                  for (final r in (o?['rank_presets'] as List? ?? []))
                    {'value': '$r', 'label': 'Top $r'}
                ],
                value: _maxRank?.toString(),
                onChanged: (v) => setState(() => _maxRank = v == null ? null : int.parse(v)),
              ),
            ),
          ]),
          const SizedBox(height: 8),
          FilledButton.tonal(onPressed: _run, child: const Text('Apply filters')),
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
          icon: Icon(_order == 'asc' ? Icons.arrow_upward : Icons.arrow_downward),
          onPressed: () {
            _order = _order == 'asc' ? 'desc' : 'asc';
            _run();
          },
        ),
      ]),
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
            for (final u in data['items'] as List) _UniCard(u: u),
          ]);
        },
      ),
    ]);
  }
}

/// University in a list: name, place, type, rank (only when known) and number of programs.
class _UniCard extends StatelessWidget {
  const _UniCard({required this.u});
  final Map<String, dynamic> u;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final n = u['program_count'] as int? ?? 0;
    return Card(
      child: InkWell(
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => UniversityDetailScreen(id: u['id']))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 16),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${u['name']}', style: t.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Row(children: [
                  Icon(Icons.place_outlined, size: 20, color: cs.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text('${ns(u['city'])}, ${ns(u['state'])}',
                        style: t.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
                  ),
                ]),
                const SizedBox(height: 10),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  Tag(Options.label(u['type'])),
                  if (u['global_rank_label'] != null)
                    Tag('World rank ${u['global_rank_label']}', color: Colors.deepPurple),
                ]),
              ]),
            ),
            const SizedBox(width: 12),
            Column(children: [
              Text('$n', style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)),
              Text(n == 1 ? 'program' : 'programs', style: t.bodyMedium),
            ]),
            const SizedBox(width: 8),
            Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
          ]),
        ),
      ),
    );
  }
}

class UniversityDetailScreen extends StatelessWidget {
  const UniversityDetailScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('University')),
        body: Loader(
          load: () async => [
            await api.get('/universities/$id'),
            await api.get('/universities/$id/programs'),
          ],
          builder: (context, data, _) {
            final u = data[0] as Map<String, dynamic>;
            final programs = (data[1]['programs'] as List).cast<Map<String, dynamic>>();
            final t = Theme.of(context).textTheme;
            final cs = Theme.of(context).colorScheme;
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1000),
                child: ListView(padding: const EdgeInsets.all(24), children: [
                  Text('${u['name']}',
                      style: t.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 8),
                  Row(children: [
                    Icon(Icons.place_outlined, color: cs.primary),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text('${ns(u['city'])}, ${ns(u['state'])}',
                          style: t.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
                    ),
                  ]),
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    Tag(Options.label(u['type'])),
                    if (u['global_rank_label'] != null)
                      Tag('World rank ${u['global_rank_label']}', color: Colors.deepPurple),
                    if (u['website'] != null)
                      OutlinedButton.icon(
                          onPressed: () => openUrl(u['website']),
                          icon: const Icon(Icons.open_in_new),
                          label: const Text('Website')),
                  ]),
                  SectionTitle('${programs.length} ${programs.length == 1 ? 'program' : 'programs'}'),
                  for (final p in programs) ProgramCard(program: p),
                ]),
              ),
            );
          },
        ),
      );
}
