import 'package:flutter/material.dart';

import '../api/api.dart';
import '../util.dart';
import 'deadlines.dart';
import 'eligibility.dart';
import 'notifications.dart';
import 'profiles.dart';
import 'programs.dart';
import 'quick_check.dart';
import 'shortlist.dart';
import 'universities.dart';

class _Dest {
  const _Dest(this.label, this.icon, this.page);
  final String label;
  final IconData icon;
  final Widget page;
}

const _dests = [
  _Dest('Programs', Icons.school, ProgramsScreen()),
  _Dest('Universities', Icons.account_balance, UniversitiesScreen()),
  _Dest('Deadlines', Icons.event, DeadlinesScreen()),
  _Dest('Quick check', Icons.fact_check, QuickCheckScreen()),
  _Dest('Eligibility', Icons.verified_user, EligibilityScreen()),
  _Dest('Shortlist', Icons.bookmark, ShortlistScreen()),
  _Dest('Profiles', Icons.person, ProfilesScreen()),
];

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _index = 0;
  String? _healthWarning;

  @override
  void initState() {
    super.initState();
    _checkHealth();
  }

  Future<void> _checkHealth() async {
    try {
      await api.get('/health');
    } on ApiException catch (e) {
      if (e.status == 503) setState(() => _healthWarning = 'Backend degraded (database or Redis down).');
    } catch (_) {
      setState(() => _healthWarning = 'Cannot reach the backend at $apiBase. Is it running?');
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width > 900;
    final phone = width < 700; // phones: menu in a drawer instead of a side rail
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(phone ? _dests[_index].label : 'German Uni Finder · ${_dests[_index].label}'),
        iconTheme: IconThemeData(color: cs.onPrimary),
        actions: const [_NotificationButton(), _AccountButton(), SizedBox(width: 8)],
      ),
      drawer: !phone
          ? null
          : NavigationDrawer(
              selectedIndex: _index,
              onDestinationSelected: (i) {
                setState(() => _index = i);
                Navigator.pop(context);
              },
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(28, 24, 16, 16),
                  child: Text('German Uni Finder',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700, color: cs.primary)),
                ),
                for (final d in _dests)
                  NavigationDrawerDestination(
                    icon: Icon(d.icon, size: 28),
                    label: Text(d.label, style: const TextStyle(fontSize: 19)),
                  ),
              ],
            ),
      body: Column(children: [
        if (_healthWarning != null)
          MaterialBanner(
            content: Text(_healthWarning!),
            actions: [
              TextButton(
                  onPressed: () => setState(() => _healthWarning = null),
                  child: const Text('Dismiss')),
            ],
          ),
        Expanded(
          child: Row(children: [
            if (!phone) ...[
            NavigationRail(
              extended: wide,
              selectedIndex: _index,
              labelType: wide ? null : NavigationRailLabelType.all,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                for (final d in _dests)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    label: Text(d.label),
                    padding: const EdgeInsets.symmetric(vertical: 10), // roomier rows
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            ],
            Expanded(
              child: IndexedStack(index: _index, children: [
                for (final d in _dests)
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1200),
                      child: d.page,
                    ),
                  ),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

class _NotificationButton extends StatelessWidget {
  const _NotificationButton();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) => !session.loggedIn
            ? const SizedBox.shrink()
            : IconButton(
                tooltip: 'Notifications',
                icon: Badge(
                  isLabelVisible: session.unread > 0,
                  label: Text('${session.unread}'),
                  child: const Icon(Icons.notifications),
                ),
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const NotificationsScreen())),
              ),
      );
}

class _AccountButton extends StatelessWidget {
  const _AccountButton();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          if (!session.loggedIn) {
            if (MediaQuery.sizeOf(context).width < 700) {
              return IconButton(
                tooltip: 'Sign in with Google',
                color: Colors.white,
                icon: const Icon(Icons.login),
                onPressed: session.startLogin,
              );
            }
            return FilledButton.icon(
              // White on the blue app bar, so it stands out.
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: Theme.of(context).colorScheme.primary,
              ),
              onPressed: session.startLogin,
              icon: const Icon(Icons.login),
              label: const Text('Sign in with Google'),
            );
          }
          final u = session.user;
          final avatar = u?['avatar_url'] as String?;
          return PopupMenuButton<String>(
            tooltip: 'Account',
            icon: CircleAvatar(
              radius: 16,
              backgroundImage: avatar != null ? NetworkImage(avatar) : null,
              child: avatar == null ? const Icon(Icons.person, size: 18) : null,
            ),
            itemBuilder: (_) => [
              PopupMenuItem(
                enabled: false,
                child: Text('${u?['full_name'] ?? ''}\n${u?['email'] ?? ''}'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(value: 'logout', child: Text('Log out')),
              const PopupMenuItem(value: 'delete', child: Text('Delete account…')),
            ],
            onSelected: (v) async {
              if (v == 'logout') {
                await session.logout();
              } else if (v == 'delete') {
                if (await _confirmDelete(context)) {
                  try {
                    await session.deleteAccount();
                    if (context.mounted) showMsg(context, 'Account deleted.');
                  } catch (e) {
                    if (context.mounted) showMsg(context, e);
                  }
                }
              }
            },
          );
        },
      );

  Future<bool> _confirmDelete(BuildContext context) async {
    final ctrl = TextEditingController();
    return await showDialog<bool>(
          context: context,
          builder: (c) => StatefulBuilder(
            builder: (c, set) => AlertDialog(
              title: const Text('Delete account'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                    'This deletes your account with all profiles, the shortlist and notifications. '
                    'Type DELETE to confirm.'),
                const SizedBox(height: 12),
                TextField(controller: ctrl, onChanged: (_) => set(() {})),
              ]),
              actions: [
                TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: Colors.red),
                  onPressed: ctrl.text == 'DELETE' ? () => Navigator.pop(c, true) : null,
                  child: const Text('Delete'),
                ),
              ],
            ),
          ),
        ) ??
        false;
  }
}
