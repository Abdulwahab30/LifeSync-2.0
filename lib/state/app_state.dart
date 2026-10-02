import 'package:flutter/widgets.dart';
import 'package:uuid/uuid.dart';

import '../core/format.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../data/settings_store.dart';
import '../services/reminders.dart';

/// Single source of truth for the UI. Holds the raw expense list in memory;
/// all totals and charts are derived from it on demand (see domain/analytics).
// ponytail: whole history lives in memory; fine for years of personal
// expenses. Move to per-period SQL queries if lists reach ~100k rows.
class AppState extends ChangeNotifier {
  AppState(this._repo, this._store, this.reminders, this.settings, this.categories, this.expenses) {
    fmt.currency = settings.currency;
  }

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
    final safe = [
      for (final e in items) known.contains(e.categoryId) ? e : e.copyWith(categoryId: Category.otherId),
    ];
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

  static bool _sameSet(Set<int> a, Set<int> b) => a.length == b.length && a.containsAll(b);
}

/// Exposes [AppState] to the tree and rebuilds dependents when it changes.
class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// For callbacks that must not subscribe to rebuilds.
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
