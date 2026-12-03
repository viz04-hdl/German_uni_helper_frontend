import 'package:http/http.dart' as http;

/// Non-web: a plain client. It keeps no cookies, so sign-in only works in the browser build.
http.Client createHttpClient() => http.Client();
