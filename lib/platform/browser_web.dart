import 'package:web/web.dart' as web;

/// Removes the one-time `code` from the address bar.
/// Keeps the current history state: Flutter's router stores its serial count there and asserts if it is null.
void replaceBrowserUrl(String path) =>
    web.window.history.replaceState(web.window.history.state, '', path);
