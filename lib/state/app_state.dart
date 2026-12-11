import 'dart:async';
import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/settings_store.dart';
import '../domain/analytics.dart';
import '../services/data_transfer.dart';
import '../services/native.dart';
import '../services/reminders.dart';

/// Single source of truth for the UI. Holds the raw expense list in memory;
/// all totals and charts are derived from it on demand (see domain/analytics).
// ponytail: whole history lives in memory; fine for years of personal
// expenses. Move to per-period SQL queries if lists reach ~100k rows.
class AppState extends ChangeNotifier {
  AppState(this._repo, this._store, this.reminders, this.settings, this.categories, this.expenses) {
    fmt.currency = settings.currency;
    addListener(() {
      _syncTimer?.cancel();
      _syncTimer = Timer(const Duration(seconds: 1), sync);
    });
  }

  Timer? _syncTimer;

  static Future<AppState> load() async {
    final repo = await Repository.open();
    final store = await SettingsStore.open();
    final reminders = Reminders();
    await reminders.init();
    final settings = store.load();
    return AppState(repo, store, reminders, settings, await repo.categories(), await repo.expenses());
  }

  final Repository _repo;
  final SettingsStore _store;
  final Reminders reminders;

  Settings settings;
  List<Category> categories;

  /// Newest first.
  List<Expense> expenses;

  static const _uuid = Uuid();
  static String newId() => _uuid.v4();

  Category category(String id) =>
      categories.where((c) => c.id == id).firstOrNull ??
      categories.firstWhere((c) => c.id == Category.otherId, orElse: () => defaultCategories.last);

  String categoryName(String id) => category(id).name;

  Future<void> saveExpense(Expense e) async {
    await _repo.saveExpense(e);
    expenses = [...expenses.where((x) => x.id != e.id), e]
      ..sort((a, b) {
        final c = b.occurredAt.compareTo(a.occurredAt);
        return c != 0 ? c : b.createdAt.compareTo(a.createdAt);
      });
    notifyListeners();
  }

  Future<void> deleteExpense(String id) async {
    await _repo.deleteExpense(id);
    expenses = expenses.where((x) => x.id != id).toList();
    notifyListeners();
  }

  Future<void> saveCategory(Category c) async {
    await _repo.saveCategory(c);
    categories = await _repo.categories();
    notifyListeners();
  }

  Future<void> deleteCategory(String id) async {
    if (id == Category.otherId) return;
    await _repo.deleteCategory(id);
    categories = await _repo.categories();
    expenses = await _repo.expenses();
    notifyListeners();
  }

  /// Returns the number of expenses imported.
  Future<int> import(List<Category> cats, List<Expense> items) async {
    final known = {...categories.map((c) => c.id), ...cats.map((c) => c.id)};
    final safe = [for (final e in items) known.contains(e.categoryId) ? e : e.copyWith(categoryId: Category.otherId)];
    await _repo.import(cats, safe);
    categories = await _repo.categories();
    expenses = await _repo.expenses();
    notifyListeners();
    return safe.length;
  }

  Future<void> updateSettings(Settings s) async {
    final old = settings;
    settings = s;
    fmt.currency = s.currency;
    notifyListeners();
    await _store.save(s);
    if (old.reminderEnabled != s.reminderEnabled ||
        old.reminderHour != s.reminderHour ||
        old.reminderMinute != s.reminderMinute ||
        old.reminderMessage != s.reminderMessage ||
        !_sameSet(old.reminderDays, s.reminderDays) ||
        !old.onboarded && s.onboarded) {
      await reminders.schedule(s);
    }
  }

  String? get backupFolder => _store.backupFolder;

  /// Remembers [folder] for automatic backups and writes one right away.
  Future<void> setBackupFolder(String? folder) async {
    await _store.setBackupFolder(folder);
    notifyListeners();
  }

  /// Pushes the latest data to the home-screen widget and the backup folder.
  /// Runs a second after any change.
  Future<void> sync() async {
    try {
      await Native.updateWidget(jsonEncode(widgetData(DateTime.now())));
    } catch (e) {
      debugPrint('widget update failed: $e');
    }
    final folder = backupFolder;
    if (folder == null || expenses.isEmpty) return;
    try {
      await writeAutoBackup(folder, backupJson(expenses.reversed.toList(), categories, settings.currency));
    } catch (e) {
      // Folder deleted or permission revoked: keep the setting so the user
      // sees it in Settings and can pick a new one.
      debugPrint('auto backup failed: $e');
    }
  }

  /// What the widget shows: totals, the latest three expenses and the four
  /// categories used most in the last 60 days (padded with the first ones).
  Map<String, Object> widgetData(DateTime now) {
    final since = addDays(now, -60);
    final uses = <String, int>{};
    for (final e in expenses) {
      if (e.occurredAt.isBefore(since)) break;
      uses[e.categoryId] = (uses[e.categoryId] ?? 0) + 1;
    }
    final ids = <String>{
      ...(uses.keys.toList()..sort((a, b) => uses[b]!.compareTo(uses[a]!))),
      ...categories.map((c) => c.id),
    }.where((id) => categories.any((c) => c.id == id)).take(4);
    return {
      'today': fmt.money(totalOf(inPeriod(expenses, Period(dayOf(now), addDays(now, 1))))),
      'month': fmt.money(totalOf(inPeriod(expenses, Period.month(now)))),
      'recent': [for (final e in expenses.take(3)) '${e.title} · ${fmt.money(e.amount)}'],
      'cats': [
        for (final id in ids) {'id': id, 'name': categoryName(id)},
      ],
    };
  }

  static bool _sameSet(Set<int> a, Set<int> b) => a.length == b.length && a.containsAll(b);
}

/// Exposes [AppState] to the tree and rebuilds dependents when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// For callbacks that must not subscribe to rebuilds.
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
