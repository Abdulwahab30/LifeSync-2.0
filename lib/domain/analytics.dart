/// Every number the UI shows is derived here from the raw expense list.
/// Nothing is cached or stored, so edits and deletions are reflected
/// everywhere automatically.
library;

import 'dart:math' as math;

import '../data/models.dart';

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime monthOf(DateTime d) => DateTime(d.year, d.month);
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);
DateTime addMonths(DateTime m, int n) => DateTime(m.year, m.month + n);

/// Calendar-day distance, immune to DST hour shifts.
int daysBetween(DateTime a, DateTime b) =>
    DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

/// Half-open range of whole days: [start, end).
class Period {
  Period(DateTime start, DateTime end)
      : start = dayOf(start),
        end = dayOf(end);

  factory Period.month(DateTime m) => Period(monthOf(m), addMonths(monthOf(m), 1));

  /// The last [n] days, ending with today.
  factory Period.lastDays(int n, DateTime now) => Period(addDays(now, -(n - 1)), addDays(now, 1));

  /// Last [n] whole months, including the current one.
  factory Period.lastMonths(int n, DateTime now) =>
      Period(addMonths(monthOf(now), -(n - 1)), addMonths(monthOf(now), 1));

  final DateTime start;
  final DateTime end;

  int get days => daysBetween(start, end);
  bool contains(DateTime t) => !t.isBefore(start) && t.isBefore(end);
  List<DateTime> get dayList => [for (var i = 0; i < days; i++) addDays(start, i)];

  /// The part of this period that has already happened.
  Period elapsed(DateTime now) {
    final cap = addDays(now, 1);
    return Period(start, end.isAfter(cap) ? (cap.isBefore(start) ? start : cap) : end);
  }

  @override
  bool operator ==(Object other) => other is Period && other.start == start && other.end == end;
  @override
  int get hashCode => Object.hash(start, end);
}

class DayTotal {
  const DayTotal(this.day, this.total, this.count);
  final DateTime day;
  final int total;
  final int count;
}

class MonthTotal {
  const MonthTotal(this.month, this.total, this.count);
  final DateTime month;
  final int total;
  final int count;
}

class CategoryTotal {
  const CategoryTotal(this.categoryId, this.total, this.count, this.share);
  final String categoryId;
  final int total;
  final int count;

  /// 0..1 of the period's total.
  final double share;
}

class Summary {
  const Summary({
    required this.total,
    required this.count,
    required this.avgPerDay,
    required this.largest,
    required this.highestDay,
    required this.lowestDay,
  });

  final int total;
  final int count;
  final double avgPerDay;
  final Expense? largest;
  final DayTotal? highestDay;

  /// Lowest day among days that had any spending.
  final DayTotal? lowestDay;
}

List<Expense> inPeriod(List<Expense> all, Period p) =>
    all.where((e) => p.contains(e.occurredAt)).toList();

int totalOf(Iterable<Expense> list) => list.fold(0, (s, e) => s + e.amount);

/// Every day of [p] with its total, including zero days.
List<DayTotal> dailyTotals(List<Expense> all, Period p) {
  final totals = <DateTime, int>{};
  final counts = <DateTime, int>{};
  for (final e in all) {
    if (!p.contains(e.occurredAt)) continue;
    final d = dayOf(e.occurredAt);
    totals[d] = (totals[d] ?? 0) + e.amount;
    counts[d] = (counts[d] ?? 0) + 1;
  }
  return [for (final d in p.dayList) DayTotal(d, totals[d] ?? 0, counts[d] ?? 0)];
}

/// Averages use only the elapsed part of the period, so the current
/// month's average isn't diluted by days that haven't happened yet.
Summary summarize(List<Expense> all, Period p, DateTime now) {
  final items = inPeriod(all, p);
  final elapsed = p.elapsed(now);
  final days = dailyTotals(items, elapsed);
  final spent = days.where((d) => d.count > 0).toList();
  final total = totalOf(items);
  return Summary(
    total: total,
    count: items.length,
    avgPerDay: elapsed.days == 0 ? 0 : total / elapsed.days,
    largest: items.isEmpty ? null : items.reduce((a, b) => b.amount > a.amount ? b : a),
    highestDay: spent.isEmpty ? null : spent.reduce((a, b) => b.total > a.total ? b : a),
    lowestDay: spent.isEmpty ? null : spent.reduce((a, b) => b.total < a.total ? b : a),
  );
}

List<CategoryTotal> categoryTotals(List<Expense> items) {
  final totals = <String, int>{};
  final counts = <String, int>{};
  for (final e in items) {
    totals[e.categoryId] = (totals[e.categoryId] ?? 0) + e.amount;
    counts[e.categoryId] = (counts[e.categoryId] ?? 0) + 1;
  }
  final sum = totalOf(items);
  return [
    for (final id in totals.keys)
      CategoryTotal(id, totals[id]!, counts[id]!, sum == 0 ? 0 : totals[id]! / sum),
  ]..sort((a, b) => b.total.compareTo(a.total));
}

/// Totals per ISO weekday, index 0 = Monday.
List<int> weekdayTotals(List<Expense> items) {
  final out = List.filled(7, 0);
  for (final e in items) {
    out[e.occurredAt.weekday - 1] += e.amount;
  }
  return out;
}

/// One entry per month from [from] to [to] inclusive, zero months included.
List<MonthTotal> monthTotals(List<Expense> all, DateTime from, DateTime to) {
  final start = monthOf(from), last = monthOf(to);
  final out = <MonthTotal>[];
  for (var m = start; !m.isAfter(last); m = addMonths(m, 1)) {
    final items = inPeriod(all, Period.month(m));
    out.add(MonthTotal(m, totalOf(items), items.length));
  }
  return out;
}

/// Months that have expenses, plus the current month, newest first.
List<DateTime> historyMonths(List<Expense> all, DateTime now) {
  final set = {monthOf(now), for (final e in all) monthOf(e.occurredAt)};
  return set.toList()..sort((a, b) => b.compareTo(a));
}

/// Percentage change from [before] to [after]; null when there is no base.
double? pctChange(num before, num after) => before == 0 ? null : (after - before) / before * 100;

class CategoryDelta {
  const CategoryDelta(this.categoryId, this.before, this.after);
  final String categoryId;
  final int before;
  final int after;
  double? get pct => pctChange(before, after);
}

class Comparison {
  const Comparison(this.before, this.after, this.categories);
  final int before;
  final int after;
  final List<CategoryDelta> categories;
  double? get pct => pctChange(before, after);
}

Comparison compare(List<Expense> all, Period before, Period after) {
  final a = inPeriod(all, before), b = inPeriod(all, after);
  final ta = {for (final c in categoryTotals(a)) c.categoryId: c.total};
  final tb = {for (final c in categoryTotals(b)) c.categoryId: c.total};
  final ids = {...ta.keys, ...tb.keys};
  return Comparison(
    totalOf(a),
    totalOf(b),
    [for (final id in ids) CategoryDelta(id, ta[id] ?? 0, tb[id] ?? 0)]
      ..sort((x, y) => math.max(y.before, y.after).compareTo(math.max(x.before, x.after))),
  );
}

/// The month-to-date of [month] versus the same number of days at the start
/// of the previous month. Avoids comparing a partial month to a full one.
(Period, Period) samePointLastMonth(DateTime month, DateTime now) {
  final cur = Period.month(month).elapsed(now);
  final prevStart = addMonths(monthOf(month), -1);
  final prevFull = Period.month(prevStart);
  final prevEnd = addDays(prevStart, cur.days);
  return (Period(prevStart, prevEnd.isAfter(prevFull.end) ? prevFull.end : prevEnd), cur);
}

/// Per-category monthly totals for the last [months] months ending at [to].
Map<String, List<int>> categoryTrend(List<Expense> all, List<String> ids, DateTime to, int months) {
  final first = addMonths(monthOf(to), -(months - 1));
  return {
    for (final id in ids)
      id: [
        for (var i = 0; i < months; i++)
          totalOf(inPeriod(all, Period.month(addMonths(first, i))).where((e) => e.categoryId == id)),
      ],
  };
}

/// Plain-language facts about the current month. Every sentence is a direct
/// calculation over stored expenses; nothing is inferred or predicted.
List<String> monthInsights(
  List<Expense> all,
  DateTime now, {
  required String Function(int minor) money,
  required String Function(String categoryId) categoryName,
  required String Function(DateTime month) monthName,
  required String Function(DateTime day) dayName,
}) {
  final month = Period.month(now);
  final items = inPeriod(all, month);
  if (items.isEmpty) return const [];
  final out = <String>[];
  final prevMonth = addMonths(monthOf(now), -1);
  final prevName = monthName(prevMonth);

  final cats = categoryTotals(items);
  final top = cats.first;
  out.add('You spent ${money(top.total)} on ${categoryName(top.categoryId)} this month, '
      '${(top.share * 100).round()}% of your spending.');

  final s = summarize(all, month, now);
  final prev = summarize(all, Period.month(prevMonth), now);
  if (prev.count > 0 && month.elapsed(now).days >= 7) {
    final pct = pctChange(prev.avgPerDay, s.avgPerDay)!;
    if (pct.abs() >= 1) {
      out.add('Your average daily spending is ${pct > 0 ? 'up' : 'down'} ${pct.abs().round()}% '
          'on $prevName (${money(s.avgPerDay.round())} vs ${money(prev.avgPerDay.round())}).');
    }
  }

  if (s.highestDay != null && s.count > 1) {
    out.add('${dayName(s.highestDay!.day)} was your highest-spending day this month '
        '(${money(s.highestDay!.total)}).');
  }

  final (before, after) = samePointLastMonth(now, now);
  final cmp = compare(all, before, after);
  final movers = cmp.categories.where((c) => c.pct != null && c.before >= 100 && c.pct!.abs() >= 15).toList()
    ..sort((a, b) => (b.after - b.before).abs().compareTo((a.after - a.before).abs()));
  if (movers.isNotEmpty) {
    final m = movers.first;
    out.add('${categoryName(m.categoryId)} spending is ${m.pct! > 0 ? 'up' : 'down'} '
        '${m.pct!.abs().round()}% compared with the same point in $prevName.');
  }
  return out;
}

// ---------------------------------------------------------------------------
// Expense list filtering
// ---------------------------------------------------------------------------

enum SortOrder {
  newest('Newest'),
  oldest('Oldest'),
  highest('Highest amount'),
  lowest('Lowest amount');

  const SortOrder(this.label);
  final String label;
}

class ExpenseFilter {
  const ExpenseFilter({
    this.query = '',
    this.period,
    this.categories = const {},
    this.methods = const {},
    this.min,
    this.max,
    this.sort = SortOrder.newest,
  });

  final String query;
  final Period? period;
  final Set<String> categories;
  final Set<PaymentMethod> methods;
  final int? min;
  final int? max;
  final SortOrder sort;

  /// Number of active refinements, excluding the search text and sort.
  int get activeCount =>
      (period != null ? 1 : 0) +
      (categories.isNotEmpty ? 1 : 0) +
      (methods.isNotEmpty ? 1 : 0) +
      (min != null || max != null ? 1 : 0);

  ExpenseFilter copyWith({
    String? query,
    Period? Function()? period,
    Set<String>? categories,
    Set<PaymentMethod>? methods,
    int? Function()? min,
    int? Function()? max,
    SortOrder? sort,
  }) =>
      ExpenseFilter(
        query: query ?? this.query,
        period: period != null ? period() : this.period,
        categories: categories ?? this.categories,
        methods: methods ?? this.methods,
        min: min != null ? min() : this.min,
        max: max != null ? max() : this.max,
        sort: sort ?? this.sort,
      );
}

List<Expense> applyFilter(
  List<Expense> all,
  ExpenseFilter f,
  String Function(String categoryId) categoryName,
) {
  final q = f.query.trim().toLowerCase();
  final out = all.where((e) {
    if (f.period != null && !f.period!.contains(e.occurredAt)) return false;
    if (f.categories.isNotEmpty && !f.categories.contains(e.categoryId)) return false;
    if (f.methods.isNotEmpty && !f.methods.contains(e.paymentMethod)) return false;
    if (f.min != null && e.amount < f.min!) return false;
    if (f.max != null && e.amount > f.max!) return false;
    if (q.isEmpty) return true;
    return e.title.toLowerCase().contains(q) ||
        categoryName(e.categoryId).toLowerCase().contains(q) ||
        (e.notes?.toLowerCase().contains(q) ?? false);
  }).toList();
  int byDate(Expense a, Expense b) {
    final c = a.occurredAt.compareTo(b.occurredAt);
    return c != 0 ? c : a.createdAt.compareTo(b.createdAt);
  }

  out.sort(switch (f.sort) {
    SortOrder.newest => (a, b) => byDate(b, a),
    SortOrder.oldest => byDate,
    SortOrder.highest => (a, b) => b.amount.compareTo(a.amount),
    SortOrder.lowest => (a, b) => a.amount.compareTo(b.amount),
  });
  return out;
}
