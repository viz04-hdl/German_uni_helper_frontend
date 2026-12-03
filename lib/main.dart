import 'package:flutter/material.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'api/api.dart';
import 'screens/auth_callback.dart';
import 'screens/shell.dart';
import 'util.dart';

Future<void> main() async {
  usePathUrlStrategy();
  WidgetsFlutterBinding.ensureInitialized();
  // After Google sign-in the backend sets the auth cookies and redirects to /auth/callback (or ?error=...).
  final uri = Uri.base;
  final isCallback = uri.path == '/auth/callback';
  if (!isCallback) await session.load(); // the callback page does its own GET /auth/me
  Options.load().catchError((_) {}); // labels; screens retry on their own
  runApp(App(
    home: isCallback
        ? AuthCallbackScreen(error: uri.queryParameters['error'])
        : const Shell(),
  ));
}

class App extends StatelessWidget {
  const App({super.key, required this.home});
  final Widget home;

  @override
  Widget build(BuildContext context) {
    final base = ThemeData(colorSchemeSeed: const Color(0xFF1F5FAD), useMaterial3: true);
    final cs = base.colorScheme;
    return MaterialApp(
      title: 'German Uni Finder',
      debugShowCheckedModeBanner: false,
      theme: base.copyWith(
        visualDensity: VisualDensity.comfortable,
        scaffoldBackgroundColor: const Color(0xFFF6F8FC),
        appBarTheme: AppBarTheme(
          backgroundColor: cs.primary,
          foregroundColor: cs.onPrimary,
          titleTextStyle: base.textTheme.titleLarge
              ?.copyWith(color: cs.onPrimary, fontSize: 24, fontWeight: FontWeight.w600),
        ),
        cardTheme: CardThemeData(
          elevation: 0,
          color: Colors.white,
          margin: const EdgeInsets.symmetric(vertical: 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(color: cs.outlineVariant),
          ),
        ),
        inputDecorationTheme: const InputDecorationTheme(
          border: OutlineInputBorder(),
          filled: true,
          fillColor: Colors.white,
        ),
        navigationRailTheme: NavigationRailThemeData(
          backgroundColor: Colors.white,
          minExtendedWidth: 290,
          minWidth: 96,
          selectedLabelTextStyle: TextStyle(
              fontSize: 21, fontWeight: FontWeight.w700, color: cs.primary),
          unselectedLabelTextStyle: TextStyle(
              fontSize: 21, fontWeight: FontWeight.w500, color: cs.onSurfaceVariant),
          selectedIconTheme: IconThemeData(size: 32, color: cs.primary),
          unselectedIconTheme: IconThemeData(size: 32, color: cs.onSurfaceVariant),
          indicatorColor: cs.primaryContainer,
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 16),
              textStyle: const TextStyle(fontSize: 16)),
        ),
      ),
      // All text one step larger than Material's defaults.
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.15)),
        child: child!,
      ),
      home: home,
    );
  }
}
