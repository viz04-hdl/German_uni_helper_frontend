import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

/// Browser client that sends and stores the backend's HttpOnly auth cookies (`credentials: include`).
http.Client createHttpClient() => BrowserClient()..withCredentials = true;
