import 'dart:convert';
import 'dart:io';

import 'native.dart';

/// GitHub repo whose releases are the app's update channel.
const releasesRepo = 'Abdulwahab30/LifeSync-2.0';

typedef Update = ({String version, String url, String notes});

/// Asks GitHub for the latest release. Returns it if it's newer than the
/// installed app, otherwise null (also on any network or parse failure).
Future<Update?> checkForUpdate() async {
  if (Native.version.isEmpty) return null; // not Android
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final req = await client.getUrl(Uri.https('api.github.com', '/repos/$releasesRepo/releases/latest'));
    req.headers.set(HttpHeaders.acceptHeader, 'application/vnd.github+json');
    final res = await req.close().timeout(const Duration(seconds: 10));
    if (res.statusCode != 200) return null;
    final j = jsonDecode(await res.transform(utf8.decoder).join()) as Map;
    final latest = '${j['tag_name']}'.replaceFirst(RegExp('^v'), '');
    if (!isNewer(latest, Native.version)) return null;
    final apk = (j['assets'] as List? ?? const []).cast<Map>().where((a) => '${a['name']}'.endsWith('.apk')).firstOrNull;
    return (version: latest, url: '${apk?['browser_download_url'] ?? j['html_url']}', notes: '${j['body'] ?? ''}'.trim());
  } catch (_) {
    return null;
  } finally {
    client.close();
  }
}

/// True if dotted version [a] is greater than [b] ("1.0.10" > "1.0.9").
/// Anything after "+" or "-" is ignored.
bool isNewer(String a, String b) {
  List<int> parts(String v) => [for (final x in v.split(RegExp(r'[+-]')).first.split('.')) int.tryParse(x) ?? 0];
  final x = parts(a), y = parts(b);
  for (var i = 0; i < x.length || i < y.length; i++) {
    final d = (i < x.length ? x[i] : 0) - (i < y.length ? y[i] : 0);
    if (d != 0) return d > 0;
  }
  return false;
}
