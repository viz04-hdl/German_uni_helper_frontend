import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../platform/http_client.dart';

/// Backend base URL. Override with `--dart-define=API_BASE=http://host:port`.
///
/// Use `localhost`, never `127.0.0.1`, here and in the browser's address bar: the auth cookies are tied to the host
/// name, and the backend's Google redirect URI is on `localhost`.
const String apiBase =
    String.fromEnvironment('API_BASE', defaultValue: 'http://localhost:8000');

class ApiException implements Exception {
  ApiException(this.status, this.message);
  final int status;
  final String message;

  /// Builds a readable message from `{"detail": "..."}` or a 422 list of `{loc, msg}`.
  factory ApiException.fromResponse(http.Response r) {
    String msg = 'Request failed (${r.statusCode})';
    try {
      final body = jsonDecode(utf8.decode(r.bodyBytes));
      final detail = body is Map ? body['detail'] : null;
      if (detail is String) {
        msg = detail;
      } else if (detail is List) {
        msg = detail.map((e) {
          final loc = (e['loc'] as List?)?.where((x) => x != 'body').join('.');
          return loc == null || loc.isEmpty ? '${e['msg']}' : '$loc: ${e['msg']}';
        }).join('\n');
      }
    } catch (_) {}
    return ApiException(r.statusCode, msg);
  }

  @override
  String toString() => message;
}

/// Login state: current user and unread notification count.
///
/// The tokens themselves are HttpOnly cookies set by the backend; this app never sees or stores them.
/// Logged in simply means `GET /auth/me` answered 200.
class Session extends ChangeNotifier {
  Map<String, dynamic>? user;
  int unread = 0;

  bool get loggedIn => user != null;

  /// On start-up and after the Google redirect: ask the backend who we are.
  Future<void> load() async {
    try {
      await fetchMe();
      await refreshUnread();
    } catch (_) {
      // 401 (not signed in) or backend unreachable: stay logged out.
    }
    notifyListeners();
  }

  /// Forgets the user locally (the backend clears the cookies on logout).
  void clear() {
    user = null;
    unread = 0;
    notifyListeners();
  }

  /// Full-page navigation to the backend, which redirects to Google and back to /auth/callback.
  Future<void> startLogin() => launchUrl(
        Uri.parse('$apiBase/auth/google/login'),
        webOnlyWindowName: '_self',
      );

  Future<void>? _refreshing;

  /// `POST /auth/refresh` (no body: the refresh cookie is sent automatically). Concurrent 401s share one call.
  /// Returns false if the refresh cookie is missing or no longer valid.
  Future<bool> refresh() async {
    var ok = true;
    _refreshing ??= () async {
      final r = await api._client.post(Uri.parse('$apiBase/auth/refresh'));
      if (r.statusCode >= 300) throw ApiException.fromResponse(r);
    }();
    try {
      await _refreshing;
    } catch (_) {
      ok = false;
    } finally {
      _refreshing = null;
    }
    return ok;
  }

  Future<void> fetchMe() async {
    user = await api.get('/auth/me', auth: true, probe: true);
    notifyListeners();
  }

  Future<void> refreshUnread() async {
    if (!loggedIn) return;
    final n = await api.get('/notifications', auth: true);
    unread = n['unread'] as int;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await api.post('/auth/logout', null, auth: true, probe: true);
    } catch (_) {}
    clear();
  }

  Future<void> deleteAccount() async {
    await api.delete('/auth/me', body: {'confirm': 'DELETE'}, auth: true);
    clear();
  }
}

final session = Session();
final api = Api();

/// Thin JSON client. Every request carries the auth cookies (`withCredentials`).
/// `auth: true` marks endpoints that need a login: they fail fast when logged out, and a 401 triggers one
/// `POST /auth/refresh` and a retry. `probe: true` skips the logged-out check (for /auth/me and logout).
class Api {
  final http.Client _client = createHttpClient();

  Future<dynamic> get(String path, {bool auth = false, bool probe = false}) =>
      _send('GET', path, auth: auth, probe: probe);
  Future<dynamic> post(String path, Object? body, {bool auth = false, bool probe = false}) =>
      _send('POST', path, body: body, auth: auth, probe: probe);
  Future<dynamic> patch(String path, Object? body, {bool auth = false}) =>
      _send('PATCH', path, body: body, auth: auth);
  Future<dynamic> delete(String path, {Object? body, bool auth = false}) =>
      _send('DELETE', path, body: body, auth: auth);

  Future<dynamic> _send(String method, String path,
      {Object? body, bool auth = false, bool probe = false, bool retry = true}) async {
    if (auth && !probe && !session.loggedIn) throw ApiException(401, 'Please sign in first.');
    final req = http.Request(method, Uri.parse('$apiBase$path'));
    req.headers['Accept'] = 'application/json';
    if (body != null) {
      req.headers['Content-Type'] = 'application/json';
      req.body = jsonEncode(body);
    }

    final r = await http.Response.fromStream(await _client.send(req));
    if (r.statusCode == 401 && auth && retry) {
      if (await session.refresh()) {
        return _send(method, path, body: body, auth: auth, probe: probe, retry: false);
      }
      if (session.loggedIn) session.clear();
      throw ApiException(
          401, probe ? 'Not signed in.' : 'Your session expired. Please sign in again.');
    }
    if (r.statusCode >= 400) throw ApiException.fromResponse(r);
    if (r.statusCode == 204 || r.bodyBytes.isEmpty) return null;
    return jsonDecode(utf8.decode(r.bodyBytes));
  }
}
