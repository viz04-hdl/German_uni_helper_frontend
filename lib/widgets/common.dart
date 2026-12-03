import 'package:flutter/material.dart';

import '../api/api.dart';
import '../screens/program_detail.dart';
import '../util.dart';

/// FutureBuilder with a spinner, an error message and a retry button.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder});
  final Future<T> Function() load;
  final Widget Function(BuildContext, T, VoidCallback reload) builder;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  late Future<T> _f = widget.load();

  // Block body: an arrow `() => _f = ...` would return the Future, which setState rejects.
  void _reload() => setState(() {
        _f = widget.load();
      });

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
        future: _f,
        builder: (context, s) {
          if (s.connectionState != ConnectionState.done) {
            return const SingleChildScrollView(
              padding: EdgeInsets.all(16),
              child: SkeletonList(count: 3),
            );
          }
          if (s.hasError) return ErrorBox(error: s.error!, onRetry: _reload);
          return widget.builder(context, s.data as T, _reload);
        },
      );
}

/// Loading placeholder: a few grey card shapes that gently pulse, so the page doesn't jump when data arrives.
class SkeletonList extends StatefulWidget {
  const SkeletonList({super.key, this.count = 4});
  final int count;
  @override
  State<SkeletonList> createState() => _SkeletonListState();
}

class _SkeletonListState extends State<SkeletonList> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget bar(double w, double h) => Container(
          width: w,
          height: h,
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            borderRadius: BorderRadius.circular(6),
          ),
        );
    return FadeTransition(
      opacity: Tween(begin: 0.45, end: 1.0).animate(_c),
      child: Column(children: [
        for (var i = 0; i < widget.count; i++)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                bar(i.isEven ? 320 : 260, 22),
                bar(220, 16),
                Row(children: [bar(110, 26), const SizedBox(width: 8), bar(140, 26)]),
              ]),
            ),
          ),
      ]),
    );
  }
}

class ErrorBox extends StatelessWidget {
  const ErrorBox({super.key, required this.error, this.onRetry});
  final Object error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isConn = error is! ApiException;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.error_outline, color: cs.error, size: 40),
          const SizedBox(height: 8),
          Text(isConn ? 'Cannot reach the backend at $apiBase.\n$error' : '$error',
              textAlign: TextAlign.center),
          if (onRetry != null) ...[
            const SizedBox(height: 12),
            OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ]),
      ),
    );
  }
}

/// Shows a sign-in prompt instead of [child] when logged out.
class RequireLogin extends StatelessWidget {
  const RequireLogin({super.key, required this.builder, this.what = 'this page'});
  final WidgetBuilder builder;
  final String what;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.loggedIn
            ? builder(context)
            : Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Sign in to use $what.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: session.startLogin,
                    icon: const Icon(Icons.login),
                    label: const Text('Sign in with Google'),
                  ),
                ]),
              ),
      );
}

class Pager extends StatelessWidget {
  const Pager({super.key, required this.data, required this.onPage});
  final Map<String, dynamic> data;
  final ValueChanged<int> onPage;

  @override
  Widget build(BuildContext context) {
    final page = data['page'] as int, pages = data['pages'] as int;
    return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
      IconButton(
          onPressed: page > 1 ? () => onPage(page - 1) : null,
          icon: const Icon(Icons.chevron_left)),
      Flexible(
        child: Text('Page $page of ${pages == 0 ? 1 : pages}  ·  ${data['total']} results',
            textAlign: TextAlign.center),
      ),
      IconButton(
          onPressed: page < pages ? () => onPage(page + 1) : null,
          icon: const Icon(Icons.chevron_right)),
    ]);
  }
}

/// Multi-select chips from API `{value, label}` options.
class ChipSelect extends StatelessWidget {
  const ChipSelect(
      {super.key, required this.options, required this.selected, required this.onChanged});
  final List<Map<String, dynamic>> options;
  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  Widget build(BuildContext context) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final o in options)
          FilterChip(
            label: Text('${o['label']}'),
            selected: selected.contains(o['value']),
            onSelected: (on) {
              final s = {...selected};
              on ? s.add(o['value']) : s.remove(o['value']);
              onChanged(s);
            },
          ),
      ]);
}

/// Single-select dropdown with an "Any" entry (null).
class OptionDropdown extends StatelessWidget {
  const OptionDropdown(
      {super.key,
      required this.label,
      required this.options,
      required this.value,
      required this.onChanged,
      this.anyLabel = 'Any'});
  final String label;
  final List<Map<String, dynamic>> options;
  final String? value;
  final ValueChanged<String?> onChanged;
  final String? anyLabel;

  @override
  Widget build(BuildContext context) => InputDecorator(
        decoration: InputDecoration(labelText: label, isDense: true),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String?>(
            isDense: true,
            isExpanded: true,
            value: value,
            items: [
              if (anyLabel != null) DropdownMenuItem(value: null, child: Text(anyLabel!)),
              for (final o in options)
                DropdownMenuItem(value: '${o['value']}', child: Text('${o['label']}')),
            ],
            onChanged: onChanged,
          ),
        ),
      );
}

class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color});
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: TextStyle(fontSize: 15, color: c, fontWeight: FontWeight.w500)),
    );
  }
}

/// "approx." marker for estimated or partly guessed values.
class Approx extends StatelessWidget {
  const Approx({super.key});
  @override
  Widget build(BuildContext context) => const Tag('approx. – check', color: Colors.orange);
}

/// Label: value row for detail pages.
class Fact extends StatelessWidget {
  const Fact(this.label, this.value, {super.key});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 240,
              child: Text(label, style: TextStyle(color: Theme.of(context).hintColor))),
          Expanded(
            child: Text(value,
                style: value == notStated
                    ? const TextStyle(fontStyle: FontStyle.italic, color: Colors.grey)
                    : null),
          ),
        ]),
      );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 10),
        child: Text(text,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
      );
}

/// A card that opens and closes: title (with optional icon and one-line summary) on top, [children] inside.
class DropSection extends StatelessWidget {
  const DropSection(
      {super.key,
      required this.title,
      required this.children,
      this.icon,
      this.summary,
      this.initiallyExpanded = false});
  final String title;
  final String? summary;
  final IconData? icon;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: initiallyExpanded,
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        expandedAlignment: Alignment.centerLeft,
        leading: icon == null
            ? null
            : Icon(icon, size: 28, color: Theme.of(context).colorScheme.primary),
        title: Text(title, style: t.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
        subtitle: summary == null
            ? null
            : Text(summary!, style: t.bodyMedium?.copyWith(color: Theme.of(context).hintColor)),
        children: children,
      ),
    );
  }
}

/// Program fee as one short label: "No tuition fee", "€1,500 / semester" or "Fee not stated".
String feeLabel(dynamic tuition) {
  final n = dec(tuition);
  if (n == null) return 'Fee not stated';
  return n == 0 ? 'No tuition fee' : '${eur(n)} / semester';
}

/// Compact card for a program; [program] is a ProgramOut (or Program without `university`).
class ProgramCard extends StatelessWidget {
  const ProgramCard({super.key, required this.program, this.trailing, this.extra});
  final Map<String, dynamic> program;
  final Widget? trailing;
  final Widget? extra;

  /// Kept short on purpose: name, university, duration, fee, and German only when it is required.
  @override
  Widget build(BuildContext context) {
    final p = program;
    final uni = p['university'] as Map?;
    final t = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final free = dec(p['tuition_per_sem']) == 0;
    final german = p['german_requirement'];
    return Card(
      child: InkWell(
        onTap: () => Navigator.push(context,
            MaterialPageRoute(builder: (_) => ProgramDetailScreen(id: p['id']))),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text('${p['name']}',
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w600)),
              ),
              ?trailing,
            ]),
            if (uni != null) ...[
              const SizedBox(height: 4),
              Row(children: [
                Icon(Icons.account_balance, size: 20, color: cs.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('${uni['name']} · ${ns(uni['city'])}',
                      style: t.titleMedium?.copyWith(color: cs.onSurfaceVariant)),
                ),
              ]),
            ],
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              Tag(p['duration_sem'] == null
                  ? 'Duration not stated'
                  : '${p['duration_sem']} semesters'),
              Tag(feeLabel(p['tuition_per_sem']), color: free ? Colors.green.shade700 : null),
              if (german != null) Tag('German $german required', color: Colors.red),
            ]),
            ?extra,
          ]),
        ),
      ),
    );
  }
}

Future<bool> confirm(BuildContext context, String title, String body) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('OK')),
        ],
      ),
    ) ??
    false;
