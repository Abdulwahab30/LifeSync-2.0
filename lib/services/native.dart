import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show ValueNotifier;

/// Bridge to MainActivity.kt (Android only; every call is a no-op elsewhere).
class Native {
  static const _ch = MethodChannel('lifesync/native');
  static bool get _on => Platform.isAndroid;

  /// Installed version name, e.g. "1.0.1".
  static String version = '';

  /// Set when the home-screen widget asks to add an expense: the category id,
  /// or '' for no preset. The shell consumes and clears it.
  static final addExpense = ValueNotifier<String?>(null);

  static Future<void> init() async {
    if (!_on) return;
    version = await _ch.invokeMethod<String>('version') ?? '';
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'link') _onLink(call.arguments as String?);
    });
    _onLink(await _ch.invokeMethod<String>('takeLink'));
  }

  static void _onLink(String? link) {
    final uri = link == null ? null : Uri.tryParse(link);
    if (uri?.host == 'add') addExpense.value = uri!.queryParameters['category'] ?? '';
  }

  static Future<void> openUrl(String url) async {
    if (_on) await _ch.invokeMethod('openUrl', url);
  }

  static Future<void> updateWidget(String json) async {
    if (_on) await _ch.invokeMethod('updateWidget', json);
  }

  // Backup folder (Storage Access Framework tree URI).

  static Future<String?> pickFolder() => _on ? _ch.invokeMethod<String>('pickFolder') : Future.value();
  static Future<String?> folderName(String folder) => _ch.invokeMethod<String>('folderName', folder);
  static Future<String> read(String uri) async => (await _ch.invokeMethod<String>('read', uri))!;
  static Future<void> delete(String uri) => _ch.invokeMethod('delete', uri);
  static Future<void> write(String folder, String name, String content) =>
      _ch.invokeMethod('write', {'folder': folder, 'name': name, 'content': content});

  static Future<List<({String name, String uri, DateTime modified})>> list(String folder) async => [
    for (final m in await _ch.invokeListMethod<Map>('list', folder) ?? const [])
      (name: m['name'] as String, uri: m['uri'] as String, modified: DateTime.fromMillisecondsSinceEpoch(m['modified'] as int)),
  ];
}
