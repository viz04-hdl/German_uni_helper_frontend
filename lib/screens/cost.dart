import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';

class CostScreen extends StatefulWidget {
  const CostScreen({super.key, required this.programId, required this.title});
  final String programId;
  final String title;

  @override
  State<CostScreen> createState() => _CostScreenState();
}

class _CostScreenState extends State<CostScreen> {
  final Map<String, bool> _flags = {
    'have_english_test': false,
    'have_gre': false,
    'have_gate': false,
    'have_gmat': false,
    'have_german_cert': false,
    'have_aps': false,
    'bachelor_needs_dmat': true,
    'share_flat': false,
    'include_optional': false,
  };
  static const _flagLabels = {
    'have_english_test': 'I already have an English test',
    'have_gre': 'I already have GRE',
    'have_gate': 'I already have GATE',
    'have_gmat': 'I already have GMAT',
    'have_german_cert': 'I already have a German certificate',
    'have_aps': 'I already have APS',
    'bachelor_needs_dmat': 'My bachelor needs DMAT',
    'share_flat': 'Share a flat',
    'include_optional': 'Include optional costs',
  };
  int? _year;
  Future<dynamic>? _future;

  @override
  void initState() {
    super.initState();
    _run();
  }

  void _run() => setState(() {
        _future = api.post('/costs/programs/${widget.programId}', {
          ..._flags,
          'intake_year': ?_year,
        });
      });

  @override
  Widget build(BuildContext context) {
    final thisYear = DateTime.now().year;
    final chosen = _flags.entries.where((e) => e.value).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Cost estimate')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1000),
          child: ListView(padding: const EdgeInsets.all(24), children: [
            Text(widget.title,
                style: Theme.of(context)
                    .textTheme
                    .headlineMedium
                    ?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 16),
            DropSection(
              title: 'Your situation',
              icon: Icons.tune,
              summary: '$chosen ${chosen == 1 ? 'option' : 'options'} selected · '
                  'intake year ${_year ?? 'default'}',
              children: [
                Wrap(children: [
                  for (final k in _flags.keys)
                    SizedBox(
                      width: 300,
                      child: CheckboxListTile(
                        controlAffinity: ListTileControlAffinity.leading,
                        contentPadding: EdgeInsets.zero,
                        title: Text(_flagLabels[k]!),
                        value: _flags[k],
                        onChanged: (v) {
                          _flags[k] = v ?? false;
                          _run();
                        },
                      ),
                    ),
                ]),
                const SizedBox(height: 12),
                SizedBox(
                  width: 240,
                  child: OptionDropdown(
                    label: 'Intake year',
                    anyLabel: 'Default',
                    options: [
                      for (var y = thisYear; y <= thisYear + 3; y++) {'value': '$y', 'label': '$y'}
                    ],
                    value: _year?.toString(),
                    onChanged: (v) {
                      _year = v == null ? null : int.parse(v);
                      _run();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FutureBuilder(
              future: _future,
              builder: (context, s) {
                if (s.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }
                if (s.hasError) return ErrorBox(error: s.error!, onRetry: _run);
                return _Result(c: s.data as Map<String, dynamic>);
              },
            ),
          ]),
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({required this.c});
  final Map<String, dynamic> c;

  static const _cats = {
    'before_arrival': ('Before arrival', Icons.flight_takeoff, 'before_arrival_eur'),
    'arrival': ('On arrival', Icons.home_work_outlined, 'arrival_eur'),
    'per_semester': ('Semester fees (whole program)', Icons.school_outlined, null),
    'monthly': ('Monthly living (whole program)', Icons.calendar_month, null),
  };

  @override
  Widget build(BuildContext context) {
    final t = c['totals'] as Map<String, dynamic>;
    final items = (c['items'] as List).cast<Map<String, dynamic>>();
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    String catTotal(String cat) {
      final sum = items
          .where((i) => i['category'] == cat)
          .fold<num>(0, (a, i) => a + (dec(i['amount_eur']) ?? 0));
      return eur(sum);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // ---------- headline total ----------
      Card(
        color: cs.primaryContainer,
        child: SizedBox(
          width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Total mandatory cost', style: tt.titleMedium),
            const SizedBox(height: 4),
            Text(eur(t['mandatory_total_eur']),
                style: tt.displaySmall?.copyWith(fontWeight: FontWeight.w700, color: cs.primary)),
            Text('≈ ${inr(t['mandatory_total_inr'])}   (1 EUR = ₹${c['eur_inr_rate']})',
                style: tt.titleMedium),
            const SizedBox(height: 12),
            Text('${c['university']} · ${ns(c['city'])} · '
                '${c['duration_sem']} semesters (${c['months']} months)',
                style: tt.bodyLarge?.copyWith(color: cs.onPrimaryContainer)),
          ]),
        ),
        ),
      ),
      // ---------- quick numbers: one row of equal boxes ----------
      Row(children: [
        for (final s in [
          ('Per month', eur(t['per_month_eur'])),
          ('Before arrival', eur(t['before_arrival_eur'])),
          ('During studies', eur(t['study_eur'])),
          ('Blocked account', eur(c['blocked_account_eur'])),
        ]) ...[
          Expanded(child: _Stat(s.$1, s.$2)),
          if (s.$1 != 'Blocked account') const SizedBox(width: 12),
        ],
      ]),
      const SizedBox(height: 12),

      // ---------- breakdown, one dropdown per category ----------
      for (final cat in _cats.keys)
        if (items.any((i) => i['category'] == cat))
          DropSection(
            title: _cats[cat]!.$1,
            icon: _cats[cat]!.$2,
            summary: catTotal(cat),
            children: [
              for (final i in items.where((i) => i['category'] == cat)) _CostRow(i: i, cat: cat),
            ],
          ),
      if (dec(t['optional_total_eur']) != null && dec(t['optional_total_eur'])! > 0)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text('Optional extras not in the total: ${eur(t['optional_total_eur'])}',
              style: tt.bodyLarge),
        ),
      DropSection(
        title: 'Blocked account',
        icon: Icons.account_balance_wallet_outlined,
        summary: eur(c['blocked_account_eur']),
        children: [
          Text('Not an extra cost: you deposit this money for the student visa and live on it '
              'during your first year.', style: tt.bodyLarge),
        ],
      ),
      DropSection(
        title: 'Assumptions',
        icon: Icons.rule,
        summary: 'As of ${c['as_of']}',
        children: [
          for (final a in c['assumptions'] as List)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text('• $a', style: tt.bodyLarge),
            ),
        ],
      ),
    ]);
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return SizedBox(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: tt.bodyMedium?.copyWith(color: Theme.of(context).hintColor)),
            const SizedBox(height: 4),
            Text(value, style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    );
  }
}

class _CostRow extends StatelessWidget {
  const _CostRow({required this.i, required this.cat});
  final Map<String, dynamic> i;
  final String cat;

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Wrap(spacing: 8, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Text('${i['name']}', style: tt.titleMedium),
              if (i['mandatory'] != true) const Tag('optional', color: Colors.grey),
              if (i['estimated'] == true) const Approx(),
            ]),
            if (i['note'] != null)
              Text('${i['note']}',
                  style: tt.bodyMedium?.copyWith(color: Theme.of(context).hintColor)),
          ]),
        ),
        const SizedBox(width: 16),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(eur(i['amount_eur']), style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
          if (i['unit_eur'] != null)
            Text('${eur(i['unit_eur'])} ${cat == 'monthly' ? '/ month' : '/ semester'}',
                style: tt.bodyMedium),
        ]),
      ]),
    );
  }
}
