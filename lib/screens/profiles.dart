import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import '../widgets/common.dart';

class ProfilesScreen extends StatelessWidget {
  const ProfilesScreen({super.key});

  @override
  Widget build(BuildContext context) => RequireLogin(
        what: 'profiles',
        builder: (_) => Loader(
          load: () async => await api.get('/profiles', auth: true) as List,
          builder: (context, profiles, reload) {
            final t = Theme.of(context).textTheme;
            final cs = Theme.of(context).colorScheme;
            Future<void> open([String? id]) async {
              final saved = await Navigator.push<bool>(
                  context, MaterialPageRoute(builder: (_) => ProfileFormScreen(id: id)));
              if (saved == true) reload();
            }

            Future<void> remove(Map p) async {
              if (!await confirm(context, 'Delete profile', 'Delete "${p['name']}"?')) return;
              try {
                await api.delete('/profiles/${p['id']}', auth: true);
                reload();
              } catch (e) {
                if (context.mounted) showMsg(context, e);
              }
            }

            return ListView(padding: const EdgeInsets.all(16), children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Your profiles',
                        style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text('A profile holds your grades and test scores. '
                        'Eligibility checks every program against it.',
                        style: t.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
                  ]),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                    onPressed: open, icon: const Icon(Icons.add), label: const Text('New profile')),
              ]),
              const SizedBox(height: 16),
              if (profiles.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Column(children: [
                      Icon(Icons.person_add_alt_1, size: 56, color: cs.primary),
                      const SizedBox(height: 12),
                      Text('No profiles yet', style: t.titleLarge),
                      const SizedBox(height: 4),
                      Text('Create one to see which programs you are eligible for.',
                          style: t.bodyLarge, textAlign: TextAlign.center),
                    ]),
                  ),
                ),
              for (final p in profiles)
                Card(
                  child: InkWell(
                    onTap: () => open(p['id']),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 12, 14),
                      child: Row(children: [
                        CircleAvatar(
                          radius: 24,
                          backgroundColor: cs.primaryContainer,
                          child: Text(
                              '${p['name']}'.isEmpty ? '?' : '${p['name']}'[0].toUpperCase(),
                              style: t.titleLarge?.copyWith(color: cs.primary)),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Text('${p['name']}',
                              style: t.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
                        ),
                        TextButton.icon(
                            onPressed: () => open(p['id']),
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit')),
                        IconButton(
                            tooltip: 'Delete',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => remove(p)),
                      ]),
                    ),
                  ),
                ),
            ]);
          },
        ),
      );
}

class ProfileFormScreen extends StatefulWidget {
  const ProfileFormScreen({super.key, this.id});
  final String? id;

  @override
  State<ProfileFormScreen> createState() => _ProfileFormScreenState();
}

class _ProfileFormScreenState extends State<ProfileFormScreen> {
  // field -> (label, required, isInteger, hint)
  static const _fields = <String, (String, bool, bool, String?)>{
    'name': ('Profile name', true, false, 'e.g. My main profile'),
    'cgpa': ('CGPA / percentage', true, false, 'e.g. 8.5'),
    'max_gpa': ('Best possible grade', true, false, 'e.g. 10'),
    'min_gpa': ('Lowest possible grade', true, false, 'e.g. 0'),
    'passing_gpa': ('Passing grade', true, false, 'e.g. 5'),
    'course_years': ('Bachelor length (years)', true, false, '3, 3.5 or 4'),
    'credits_earned': ('Credits earned', true, true, 'e.g. 160'),
    'ielts_score': ('IELTS', false, false, null),
    'toefl_score': ('TOEFL iBT', false, true, null),
    'pte_score': ('PTE', false, false, null),
    'duolingo_score': ('Duolingo', false, true, null),
    'gre_verbal': ('GRE Verbal', false, true, null),
    'gre_quant': ('GRE Quant', false, true, null),
    'gre_awa': ('GRE AWA', false, false, null),
  };
  static const _english = ['ielts_score', 'toefl_score', 'pte_score', 'duolingo_score'];

  final _form = GlobalKey<FormState>();
  final _ctrl = {for (final k in _fields.keys) k: TextEditingController()};
  String _creditSystem = 'other';
  String? _germanLevel;
  Map<String, dynamic>? _loaded;
  bool _loading = false, _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.id != null) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final p = await api.get('/profiles/${widget.id}', auth: true) as Map<String, dynamic>;
      _fill(p);
    } catch (e) {
      _error = '$e';
    }
    if (mounted) setState(() => _loading = false);
  }

  void _fill(Map<String, dynamic> p) {
    _loaded = p;
    for (final k in _fields.keys) {
      _ctrl[k]!.text = p[k] == null ? '' : '${p[k]}';
    }
    _creditSystem = p['credit_system'] ?? 'other';
    _germanLevel = p['german_level'];
  }

  Map<String, dynamic> _body() {
    final b = <String, dynamic>{};
    _fields.forEach((k, f) {
      final t = _ctrl[k]!.text.trim();
      if (k == 'name') {
        b[k] = t;
      } else if (t.isEmpty) {
        if (!f.$2) b[k] = null; // null clears an optional field on PATCH
      } else {
        b[k] = f.$3 ? int.parse(t) : num.parse(t);
      }
    });
    b['credit_system'] = _creditSystem;
    b['german_level'] = _germanLevel;
    return b;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_english.every((k) => _ctrl[k]!.text.trim().isEmpty)) {
      setState(() => _error = 'Enter at least one English score.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final body = _body();
      if (widget.id == null) {
        body.removeWhere((_, v) => v == null);
        final p = await api.post('/profiles', body, auth: true);
        _fill(p);
      } else {
        // Send only fields that changed.
        body.removeWhere((k, v) => '${_loaded?[k] ?? ''}' == '${v ?? ''}' ||
            (dec(_loaded?[k]) != null && dec(_loaded?[k]) == dec(v)));
        if (body.isNotEmpty) _fill(await api.patch('/profiles/${widget.id}', body, auth: true));
      }
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      setState(() => _error = e.status == 409 ? 'A profile with this name already exists.' : '$e');
    } catch (e) {
      setState(() => _error = '$e');
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final levels = Options.list(Options.programs, 'english_levels');
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    Widget section(String title, String hint, IconData icon, List<Widget> children) => Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, color: cs.primary),
                const SizedBox(width: 8),
                Text(title, style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
              ]),
              const SizedBox(height: 4),
              Text(hint, style: t.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
              const SizedBox(height: 16),
              ...children,
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: Text(widget.id == null ? 'New profile' : 'Edit profile')),
      body: _loading
          ? const SingleChildScrollView(padding: EdgeInsets.all(16), child: SkeletonList(count: 2))
          : Form(
              key: _form,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 900),
                  child: ListView(padding: const EdgeInsets.all(24), children: [
                    if (_loaded != null)
                      Card(
                        color: cs.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Row(children: [
                            Icon(Icons.calculate_outlined, size: 36, color: cs.primary),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text('German grade: ${ns(_loaded!['converted_grade'])}',
                                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                                Text('1.0 is best, 4.0 is a pass · '
                                    'ECTS equivalent: ${ns(_loaded!['ects_equivalent'])}',
                                    style: t.bodyLarge),
                              ]),
                            ),
                          ]),
                        ),
                      ),
                    section('Academics', 'Your bachelor grades and credits. Fields with * are required.',
                        Icons.school_outlined, [
                      _grid(_fields.keys.take(7)),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: 300,
                        child: OptionDropdown(
                          label: 'Credit system',
                          anyLabel: null,
                          options: const [
                            {'value': 'ects', 'label': 'ECTS'},
                            {'value': 'other', 'label': 'Other (e.g. Indian credits)'},
                          ],
                          value: _creditSystem,
                          onChanged: (v) => setState(() => _creditSystem = v!),
                        ),
                      ),
                    ]),
                    section('Tests', 'Enter at least one English score. Leave the rest empty.',
                        Icons.assignment_outlined, [
                      _grid(_fields.keys.skip(7)),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: 300,
                        child: OptionDropdown(
                          label: 'German level',
                          anyLabel: 'None',
                          options: levels,
                          value: _germanLevel,
                          onChanged: (v) => setState(() => _germanLevel = v),
                        ),
                      ),
                    ]),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: t.bodyLarge?.copyWith(color: cs.error)),
                    ],
                    const SizedBox(height: 20),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: _saving ? null : _save,
                        icon: const Icon(Icons.save_outlined),
                        label: Text(_saving ? 'Saving…' : 'Save profile'),
                      ),
                    ),
                  ]),
                ),
              ),
            ),
    );
  }

  Widget _grid(Iterable<String> keys) => Wrap(spacing: 12, runSpacing: 12, children: [
        for (final k in keys)
          SizedBox(
            width: k == 'name' ? 532 : 260,
            child: TextFormField(
              controller: _ctrl[k],
              decoration: InputDecoration(
                  labelText: _fields[k]!.$1 + (_fields[k]!.$2 ? ' *' : ''),
                  hintText: _fields[k]!.$4,
                  isDense: true),
              validator: (v) {
                final t = (v ?? '').trim();
                final f = _fields[k]!;
                if (t.isEmpty) return f.$2 ? 'Required' : null;
                if (k == 'name') return null;
                final ok = f.$3 ? int.tryParse(t) != null : num.tryParse(t) != null;
                return ok ? null : (f.$3 ? 'Whole number' : 'Number');
              },
            ),
          ),
      ]);
}
