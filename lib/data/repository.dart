import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'models.dart';

/// SQLite persistence for expenses and categories. Nothing here knows about
/// months or totals; those are derived in `domain/analytics.dart`.
class Repository {
  Repository(this._db);
  final Database _db;

  static Future<Repository> open() async {
    final db = await openDatabase(
      p.join(await getDatabasesPath(), 'lifesync.db'),
      version: 1,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: (db, _) async {
        await db.execute('''
          CREATE TABLE categories(
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            icon TEXT NOT NULL,
            color INTEGER NOT NULL,
            position INTEGER NOT NULL DEFAULT 0
          )''');
        await db.execute('''
          CREATE TABLE expenses(
            id TEXT PRIMARY KEY,
            amount INTEGER NOT NULL CHECK (amount > 0),
            title TEXT NOT NULL,
            category_id TEXT NOT NULL REFERENCES categories(id),
            occurred_at INTEGER NOT NULL,
            has_time INTEGER NOT NULL DEFAULT 0,
            notes TEXT,
            payment_method TEXT,
            recurring INTEGER NOT NULL DEFAULT 0,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )''');
        await db.execute('CREATE INDEX idx_expenses_occurred ON expenses(occurred_at)');
        final batch = db.batch();
        for (final c in defaultCategories) {
          batch.insert('categories', c.toMap());
        }
        await batch.commit(noResult: true);
      },
      // Future schema changes (budgets, income, goals) go in onUpgrade with
      // a bumped version; existing rows are never dropped.
    );
    return Repository(db);
  }

  Future<List<Expense>> expenses() async => (await _db.query(
        'expenses',
        orderBy: 'occurred_at DESC, created_at DESC',
      ))
          .map(Expense.fromMap)
          .toList();

  Future<List<Category>> categories() async =>
      (await _db.query('categories', orderBy: 'position, name')).map(Category.fromMap).toList();

  Future<void> saveExpense(Expense e) =>
      _db.insert('expenses', e.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> deleteExpense(String id) =>
      _db.delete('expenses', where: 'id = ?', whereArgs: [id]);

  Future<void> saveCategory(Category c) =>
      _db.insert('categories', c.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);

  /// Moves the category's expenses to "Other" before deleting, so no record is lost.
  Future<void> deleteCategory(String id) => _db.transaction((tx) async {
        await tx.update('expenses', {'category_id': Category.otherId},
            where: 'category_id = ?', whereArgs: [id]);
        await tx.delete('categories', where: 'id = ?', whereArgs: [id]);
      });

  /// Inserts or replaces by id, so re-importing the same backup is harmless.
  Future<void> import(List<Category> cats, List<Expense> items) => _db.transaction((tx) async {
        final b = tx.batch();
        for (final c in cats) {
          b.insert('categories', c.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
        }
        for (final e in items) {
          b.insert('expenses', e.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
        }
        await b.commit(noResult: true);
      });
}
