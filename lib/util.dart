import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'api/api.dart';

const notStated = 'not stated';

/// Decimals arrive as strings; parse before arithmetic.
num? dec(dynamic v) => v == null ? null : (v is num ? v : num.tryParse('$v'));

String ns(dynamic v) => v == null || '$v'.isEmpty ? notStated : '$v';

String eur(dynamic v) {
  final n = dec(v);
  if (n == null) return notStated;
  return '€${_group(n.toStringAsFixed(n % 1 == 0 ? 0 : 2))}';
}

String inr(dynamic v) {
  final n = dec(v);
  return n == null ? notStated : '₹${_group(n.toStringAsFixed(0))}';
}

String _group(String s) {
  final parts = s.split('.');
  final intPart = parts[0].replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
  return parts.length > 1 ? '$intPart.${parts[1]}' : intPart;
}

String yesNo(bool? v) => v == null ? notStated : (v ? 'yes' : 'no');

String humanize(String? v) =>
    v == null ? notStated : v.replaceAll('_', ' ').replaceAll('-', ' ');

/// `inferred`, `general_page` and `default` are partly guessed.
bool isApprox(String? provenance) =>
    provenance == 'inferred' || provenance == 'general_page' || provenance == 'default';

/// "WS2027" -> "Winter 2027/28", "SS2027" -> "Summer 2027".
String intakeLabel(String? v) {
  if (v == null) return notStated;
  final m = RegExp(r'^(WS|SS)(\d{4})$').firstMatch(v);
  if (m == null) return v;
  final y = int.parse(m[2]!);
  return m[1] == 'WS' ? 'Winter $y/${(y + 1) % 100}' : 'Summer $y';
}

Future<void> openUrl(String? url) async {
  if (url == null) return;
  await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
}

void showMsg(BuildContext context, Object msg) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text('$msg')));
}

/// Formats `{"IELTS": 6.5, "TOEFL iBT": 88}` as "IELTS 6.5 / TOEFL iBT 88".
String reqMap(dynamic m) {
  if (m == null) return notStated;
  if (m is Map) {
    return m.entries
        .where((e) => e.key != 'unverified')
        .map((e) => e.value is Map ? '${e.key}: ${reqMap(e.value)}' : '${e.key} ${e.value}')
        .join(' / ');
  }
  return '$m';
}

String examReq(dynamic m) {
  if (m == null) return notStated;
  var s = reqMap(m['any_of'] ?? m);
  if (m['any_of'] != null) s = 'any of: $s';
  if (m['unverified'] == true) s = '$s (unverified, check)';
  return s;
}

/// Cached `{value, label}` dropdown options from the API.
class Options {
  static Map<String, dynamic>? programs;
  static Map<String, dynamic>? universities;
  static final Map<String, String> _labels = {};

  static Future<void> load() async {
    programs ??= await api.get('/programs/filter-options');
    universities ??= await api.get('/universities/filter-options');
    for (final group in [programs!, universities!]) {
      for (final v in group.values) {
        if (v is List) {
          for (final o in v) {
            if (o is Map) _labels['${o['value']}'] = '${o['label']}';
          }
        }
      }
    }
  }

  static List<Map<String, dynamic>> list(Map<String, dynamic>? group, String key) =>
      ((group?[key] as List?) ?? []).cast<Map<String, dynamic>>();

  static String label(String? value) =>
      value == null ? notStated : (_labels[value] ?? humanize(value));
}
