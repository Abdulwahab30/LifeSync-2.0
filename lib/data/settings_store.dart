import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';

class SettingsStore {
  SettingsStore(this._prefs);
  final SharedPreferencesWithCache _prefs;

  static Future<SettingsStore> open() async => SettingsStore(
        await SharedPreferencesWithCache.create(
          cacheOptions: const SharedPreferencesWithCacheOptions(),
        ),
      );

  /// Folder (SAF tree URI) that receives automatic daily backups, or null.
  String? get backupFolder => _prefs.getString('backupFolder');
  Future<void> setBackupFolder(String? uri) =>
      uri == null ? _prefs.remove('backupFolder') : _prefs.setString('backupFolder', uri);

  Settings load() {
    const d = Settings();
    final days = _prefs.getStringList('reminderDays');
    return Settings(
      onboarded: _prefs.getBool('onboarded') ?? d.onboarded,
      currencyCode: _prefs.getString('currency') ?? d.currencyCode,
      themeMode: AppThemeMode.values
              .where((m) => m.name == _prefs.getString('theme'))
              .firstOrNull ??
          d.themeMode,
      reminderEnabled: _prefs.getBool('reminderEnabled') ?? d.reminderEnabled,
      reminderHour: _prefs.getInt('reminderHour') ?? d.reminderHour,
      reminderMinute: _prefs.getInt('reminderMinute') ?? d.reminderMinute,
      reminderDays: days == null ? d.reminderDays : days.map(int.parse).toSet(),
      reminderMessage: _prefs.getString('reminderMessage') ?? d.reminderMessage,
    );
  }

  Future<void> save(Settings s) async {
    await _prefs.setBool('onboarded', s.onboarded);
    await _prefs.setString('currency', s.currencyCode);
    await _prefs.setString('theme', s.themeMode.name);
    await _prefs.setBool('reminderEnabled', s.reminderEnabled);
    await _prefs.setInt('reminderHour', s.reminderHour);
    await _prefs.setInt('reminderMinute', s.reminderMinute);
    await _prefs.setStringList('reminderDays', s.reminderDays.map((d) => '$d').toList());
    await _prefs.setString('reminderMessage', s.reminderMessage);
  }
}
