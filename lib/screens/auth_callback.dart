import 'package:flutter/material.dart';

import '../api/api.dart';
import '../platform/browser.dart';
import 'shell.dart';

/// The backend redirects here after Google sign-in, having already set the auth cookies (or with `?error=`).
/// All this page does is confirm the login with `GET /auth/me`.
class AuthCallbackScreen extends StatefulWidget {
  const AuthCallbackScreen({super.key, this.error});
  final String? error;

  @override
  State<AuthCallbackScreen> createState() => _AuthCallbackScreenState();
}

class _AuthCallbackScreenState extends State<AuthCallbackScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _error = widget.error;
    replaceBrowserUrl('/');
    if (_error == null) _confirm();
  }

  Future<void> _confirm() async {
    try {
      await session.fetchMe();
      await session.refreshUnread();
      if (mounted) _goHome();
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  void _goHome() => Navigator.of(context)
      .pushReplacement(MaterialPageRoute(builder: (_) => const Shell()));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: _error == null
              ? const Column(mainAxisSize: MainAxisSize.min, children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Signing you in…'),
                ])
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Sign-in failed: $_error', textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    FilledButton(
                        onPressed: session.startLogin, child: const Text('Try again')),
                    const SizedBox(width: 8),
                    TextButton(onPressed: _goHome, child: const Text('Continue without login')),
                  ]),
                ]),
        ),
      );
}
