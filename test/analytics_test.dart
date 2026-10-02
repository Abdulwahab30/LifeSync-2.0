import 'package:flutter_test/flutter_test.dart';
import 'package:lifesync/data/models.dart';
import 'package:lifesync/domain/analytics.dart';

var _n = 0;
Expense e(DateTime at, int amount, {String cat = 'food', String title = 'x', PaymentMethod? pm, String? notes}) => Expense(
      id: '${_n++}',
      amount: amount,
      title: title,
      categoryId: cat,
      occurredAt: at,
      hasTime: true,
      notes: notes,
      paymentMethod: pm,
      createdAt: at,
      updatedAt: at,
    );

void main() {
  final now = DateTime(2026, 10, 10, 21);
  final data = [
    e(DateTime(2026, 10, 1, 9), 10000),
    e(DateTime(2026, 10, 1, 20), 5000, cat: 'transport'),
    e(DateTime(2026, 10, 4, 13), 45000, cat: 'shopping', title: 'Clothes'),
    e(DateTime(2026, 10, 10, 8), 2000),
    e(DateTime(2026, 9, 3), 30000),
    e(DateTime(2026, 9, 25), 99999, cat: 'transport'), // after the same-point cutoff
    e(DateTime(2026, 8, 15), 1000),
  ];

  test('period day counts are calendar days, unaffected by DST', () {
    expect(Period.month(DateTime(2026, 3)).days, 31);
    expect(Period.month(DateTime(2026, 2)).days, 28);
    expect(Period.lastDays(7, now).days, 7);
    expect(Period.lastMonths(3, now).start, DateTime(2026, 8));
  });

  test('current month average uses only elapsed days', () {
    final s = summarize(data, Period.month(now), now);
    expect(s.total, 62000);
    expect(s.count, 4);
    expect(s.avgPerDay, 6200); // 62000 / 10 days so far
    expect(s.largest!.title, 'Clothes');
    expect(s.highestDay!.day, DateTime(2026, 10, 4));
    expect(s.lowestDay!.total, 2000);
  });

  test('completed month averages over all its days', () {
    final s = summarize(data, Period.month(DateTime(2026, 9)), now);
    expect(s.avgPerDay, closeTo((30000 + 99999) / 30, 1e-9));
  });

  test('daily totals include zero days', () {
    final d = dailyTotals(data, Period.month(now));
    expect(d.length, 31);
    expect(d[0].total, 15000);
    expect(d[0].count, 2);
    expect(d[1].total, 0);
  });

  test('category shares sum to one and sort descending', () {
    final c = categoryTotals(inPeriod(data, Period.month(now)));
    expect(c.first.categoryId, 'shopping');
    expect(c.fold<double>(0, (s, x) => s + x.share), closeTo(1, 1e-9));
  });

  test('same-point comparison excludes the rest of last month', () {
    final (before, after) = samePointLastMonth(now, now);
    expect(before, Period(DateTime(2026, 9, 1), DateTime(2026, 9, 11)));
    final cmp = compare(data, before, after);
    expect(cmp.before, 30000);
    expect(cmp.after, 62000);
    expect(cmp.pct, closeTo(106.67, 0.01));
    final transport = cmp.categories.firstWhere((x) => x.categoryId == 'transport');
    expect(transport.before, 0);
    expect(transport.pct, isNull);
  });

  test('same-point clamps to a shorter previous month', () {
    final (before, _) = samePointLastMonth(DateTime(2026, 3), DateTime(2026, 3, 31));
    expect(before.end, DateTime(2026, 3, 1)); // February has only 28 days
  });

  test('month totals include empty months; history keeps past months', () {
    final m = monthTotals(data, DateTime(2026, 7), DateTime(2026, 10));
    expect([for (final x in m) x.total], [0, 1000, 129999, 62000]);
    expect(historyMonths(data, now), [DateTime(2026, 10), DateTime(2026, 9), DateTime(2026, 8)]);
  });

  test('editing an expense changes derived totals', () {
    final edited = [for (final x in data) x.title == 'Clothes' ? x.copyWith(amount: 5000) : x];
    expect(summarize(edited, Period.month(now), now).total, 22000);
  });

  test('filter searches title, category and notes; sorts by amount', () {
    final list = [
      e(now, 300, title: 'Dinner'),
      e(now, 100, title: 'Taxi', cat: 'transport', pm: PaymentMethod.cash),
      e(now, 200, title: 'Gift', notes: 'for dinner party'),
    ];
    String name(String id) => id == 'food' ? 'Food' : 'Transport';
    expect(applyFilter(list, const ExpenseFilter(query: 'dinner'), name).length, 2);
    expect(applyFilter(list, const ExpenseFilter(query: 'transport'), name).single.title, 'Taxi');
    expect(applyFilter(list, const ExpenseFilter(methods: {PaymentMethod.cash}), name).single.title, 'Taxi');
    expect(applyFilter(list, const ExpenseFilter(min: 150, max: 250), name).single.title, 'Gift');
    expect([for (final x in applyFilter(list, const ExpenseFilter(sort: SortOrder.lowest), name)) x.amount], [100, 200, 300]);
  });

  test('insights state only calculated facts', () {
    final lines = monthInsights(
      data,
      now,
      money: (m) => '${m ~/ 100}',
      categoryName: (id) => id,
      monthName: (m) => 'M${m.month}',
      dayName: (d) => 'D${d.day}',
    );
    expect(lines.first, 'You spent 450 on shopping this month, 73% of your spending.');
    expect(lines, contains('D4 was your highest-spending day this month (450).'));
  });
}
