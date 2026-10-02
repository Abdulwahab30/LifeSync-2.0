import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../domain/analytics.dart';
import '../state/app_state.dart';
import 'charts.dart';
import 'widgets.dart';

enum _Range {
  week('7 days'),
  days30('30 days'),
  thisMonth('This month'),
  lastMonth('Last month'),
  months3('3 months'),
  months6('6 months'),
  year('1 year'),
  custom('Custom');

  const _Range(this.label);
  final String label;
}

class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  _Range _range = _Range.thisMonth;
  Period? _custom;
  DateTime? _compareA;
  DateTime? _compareB;

  Period _period(DateTime now) => switch (_range) {
        _Range.week => Period.lastDays(7, now),
        _Range.days30 => Period.lastDays(30, now),
        _Range.thisMonth => Period.month(now),
        _Range.lastMonth => Period.month(addMonths(now, -1)),
        _Range.months3 => Period.lastMonths(3, now),
        _Range.months6 => Period.lastMonths(6, now),
        _Range.year => Period.lastMonths(12, now),
        _Range.custom => _custom ?? Period.month(now),
      };

  Future<void> _select(_Range r) async {
    if (r == _Range.custom) {
      final now = DateTime.now();
      final picked = await showDateRangePicker(
        context: context,
        firstDate: DateTime(2000),
        lastDate: now,
        initialDateRange: _custom == null ? null : DateTimeRange(start: _custom!.start, end: addDays(_custom!.end, -1)),
      );
      if (picked == null) return;
      _custom = Period(picked.start, addDays(picked.end, 1));
    }
    setState(() => _range = r);
  }

  Future<DateTime?> _pickMonth(List<DateTime> months, DateTime current) => showGlassSheet<DateTime>(
        context,
        (ctx) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.symmetric(vertical: 12),
          children: [
            for (final m in months)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                title: Text(fmt.month(m), style: ctx.text.bodyLarge),
                trailing: m == current ? Icon(LucideIcons.check, color: ctx.palette.accentText, size: 20) : null,
                onTap: () => Navigator.pop(ctx, m),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = context.palette;
    final now = DateTime.now();
    final period = _period(now);
    final items = inPeriod(app.expenses, period);
    final s = summarize(app.expenses, period, now);
    final lastDay = addDays(period.end, -1);
    final anchorMonth = monthOf(lastDay.isAfter(now) ? now : lastDay);

    // Spending over time: daily up to a quarter, monthly beyond that.
    final daily = period.days <= 92;
    final days = daily ? dailyTotals(app.expenses, period.elapsed(now)) : const <DayTotal>[];
    final months = daily ? const <MonthTotal>[] : monthTotals(app.expenses, period.start, lastDay.isAfter(now) ? now : lastDay);

    final trend = monthTotals(app.expenses, addMonths(anchorMonth, -5), anchorMonth);
    final cats = categoryTotals(items);
    final weekdays = weekdayTotals(items);

    final history = historyMonths(app.expenses, now);
    final b = _compareB ?? anchorMonth;
    final a = _compareA ?? addMonths(b, -1);
    // An in-progress month is compared against the same number of days of the other.
    final bElapsed = Period.month(b).elapsed(now);
    final aFull = Period.month(a);
    final aEnd = addDays(a, bElapsed.days);
    final cmp = compare(app.expenses, b == monthOf(now) ? Period(a, aEnd.isAfter(aFull.end) ? aFull.end : aEnd) : aFull, bElapsed);

    final topIds = cats.take(3).map((c) => c.categoryId).toList();
    final catTrend = categoryTrend(app.expenses, topIds, anchorMonth, 6);
    final trendMonths = [for (var i = 5; i >= 0; i--) addMonths(anchorMonth, -i)];

    final insights = monthInsights(
      app.expenses,
      now,
      money: fmt.money,
      categoryName: app.categoryName,
      monthName: fmt.monthName,
      dayName: fmt.dayLong,
    );

    return CustomScrollView(slivers: [
      SliverSafeArea(
        bottom: false,
        sliver: SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 18, gutter, 14),
            child: Text('Analytics', style: context.text.headlineMedium),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Pills(
          values: _Range.values,
          selected: _range,
          label: (r) => r == _Range.custom && _custom != null && _range == _Range.custom ? fmt.period(_custom!) : r.label,
          onSelected: _select,
        ),
      ),
      if (app.expenses.isEmpty)
        const SliverToBoxAdapter(
          child: EmptyState(
            title: 'Nothing to analyse yet',
            body: 'Charts and comparisons are calculated from the expenses you record.',
          ),
        )
      else ...[
        // Summary
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 26, gutter, 0),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(fmt.period(period), style: context.text.labelMedium),
              const SizedBox(height: 6),
              Text(fmt.money(s.total), style: context.text.displaySmall),
              const SizedBox(height: 22),
              StatRow([
                Stat('Daily average', fmt.money(s.avgPerDay.round())),
                Stat('Transactions', '${s.count}'),
              ]),
              const SizedBox(height: 18),
              StatRow([
                Stat('Highest day', s.highestDay == null ? '–' : fmt.money(s.highestDay!.total),
                    detail: s.highestDay == null ? null : fmt.dayShort(s.highestDay!.day)),
                Stat('Lowest day', s.lowestDay == null ? '–' : fmt.money(s.lowestDay!.total),
                    detail: s.lowestDay == null ? null : '${fmt.dayShort(s.lowestDay!.day)} · days with spending'),
              ]),
            ]),
          ),
        ),
        // Spending over time
        const SliverToBoxAdapter(child: SectionLabel('Spending over time')),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter - 4),
            child: Glass(
              padding: const EdgeInsets.fromLTRB(12, 20, 8, 10),
              child: daily
                  ? (days.length < 2
                      ? _tooShort(context)
                      : Lines(
                          series: [LineSeries('Spending', [for (final d in days) d.total], p.chart)],
                          axisLabels: dayAxisLabels([for (final d in days) d.day]),
                          tipTitles: [for (final d in days) fmt.dayShort(d.day)],
                        ))
                  : Lines(
                      series: [LineSeries('Spending', [for (final m in months) m.total], p.chart)],
                      axisLabels: [for (final (i, m) in months.indexed) months.length <= 6 || i.isEven ? fmt.monthShort(m.month) : ''],
                      tipTitles: [for (final m in months) fmt.month(m.month)],
                    ),
            ),
          ),
        ),
        // Weekday pattern
        SliverToBoxAdapter(
          child: SectionLabel('By day of week',
              trailing: Text('Total in range', style: context.text.labelSmall)),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter - 4),
            child: Bars(
              values: weekdays,
              axisLabels: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
              tipTitles: const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'],
              highlight: items.isEmpty ? null : weekdays.indexOf(weekdays.reduce((x, y) => x > y ? x : y)),
              height: 160,
            ),
          ),
        ),
        // Categories
        const SliverToBoxAdapter(child: SectionLabel('Categories')),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter),
            child: cats.isEmpty
                ? Text('No expenses in this range.', style: context.text.bodySmall)
                : CategoryBreakdown(totals: cats, categoryOf: app.category),
          ),
        ),
        // Monthly trend
        SliverToBoxAdapter(
          child: SectionLabel('Monthly trend', trailing: Text('6 months to ${fmt.monthShort(anchorMonth)}', style: context.text.labelSmall)),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter - 4),
            child: Bars(
              values: [for (final t in trend) t.total],
              axisLabels: [for (final t in trend) fmt.monthShort(t.month)],
              tipTitles: [for (final t in trend) fmt.month(t.month)],
              highlight: trend.length - 1,
              height: 170,
            ),
          ),
        ),
        // Month comparison
        const SliverToBoxAdapter(child: SectionLabel('Compare months')),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                  child: _MonthButton(
                    month: a,
                    onTap: () async {
                      final m = await _pickMonth(history, a);
                      if (m != null) setState(() => _compareA = m);
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text('vs', style: context.text.labelMedium),
                ),
                Expanded(
                  child: _MonthButton(
                    month: b,
                    onTap: () async {
                      final m = await _pickMonth(history, b);
                      if (m != null) setState(() => _compareB = m);
                    },
                  ),
                ),
              ]),
              const SizedBox(height: 18),
              _CompareRow(label: 'Total spending', before: cmp.before, after: cmp.after, pct: cmp.pct, strong: true),
              if (b == monthOf(now))
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text('${fmt.monthName(b)} is in progress, so both months are compared over their first ${bElapsed.days} ${bElapsed.days == 1 ? 'day' : 'days'}.', style: context.text.labelSmall),
                ),
              const Divider(),
              for (final c in cmp.categories.take(8))
                _CompareRow(label: app.categoryName(c.categoryId), before: c.before, after: c.after, pct: c.pct, dot: Color(app.category(c.categoryId).color)),
            ]),
          ),
        ),
        // Category trend
        if (topIds.isNotEmpty) ...[
          const SliverToBoxAdapter(child: SectionLabel('Top categories over time')),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: gutter - 4),
              child: Lines(
                series: [
                  for (final id in topIds) LineSeries(app.categoryName(id), catTrend[id]!, Color(app.category(id).color)),
                ],
                axisLabels: [for (final m in trendMonths) fmt.monthShort(m)],
                tipTitles: [for (final m in trendMonths) fmt.month(m)],
                height: 180,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 12, gutter, 0),
              child: Wrap(spacing: 18, runSpacing: 8, children: [
                for (final id in topIds)
                  Row(mainAxisSize: MainAxisSize.min, children: [
                    CategoryDot(Color(app.category(id).color)),
                    const SizedBox(width: 6),
                    Text(app.categoryName(id), style: context.text.labelMedium),
                  ]),
              ]),
            ),
          ),
        ],
        if (insights.isNotEmpty) ...[
          SliverToBoxAdapter(child: SectionLabel('${fmt.monthName(now)} in numbers')),
          SliverList.list(children: [
            for (final line in insights)
              Padding(
                padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Container(margin: const EdgeInsets.only(top: 9, right: 12), width: 10, height: 2, color: p.accentText),
                  Expanded(child: Text(line, style: context.text.bodyMedium!.copyWith(color: p.textMuted))),
                ]),
              ),
          ]),
        ],
      ],
      const SliverToBoxAdapter(child: SizedBox(height: navClearance)),
    ]);
  }

  Widget _tooShort(BuildContext context) => SizedBox(
        height: 120,
        child: Center(child: Text('Not enough days in this range yet.', style: context.text.bodySmall)),
      );
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({required this.month, required this.onTap});
  final DateTime month;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.field,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: p.hairline)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          child: Row(children: [
            Expanded(child: Text(fmt.month(month), style: context.text.bodyMedium!.copyWith(fontWeight: FontWeight.w500))),
            Icon(LucideIcons.chevronDown, size: 16, color: p.textMuted),
          ]),
        ),
      ),
    );
  }
}

class _CompareRow extends StatelessWidget {
  const _CompareRow({required this.label, required this.before, required this.after, required this.pct, this.dot, this.strong = false});
  final String label;
  final int before;
  final int after;
  final double? pct;
  final Color? dot;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final style = strong ? context.text.titleSmall! : context.text.bodyMedium!;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        if (dot != null) ...[CategoryDot(dot!), const SizedBox(width: 10)],
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: style),
            const SizedBox(height: 2),
            Text('${fmt.money(before)} → ${fmt.money(after)}', style: context.text.labelSmall),
          ]),
        ),
        Delta(pct, empty: after == 0 ? '–' : 'New', style: context.text.labelMedium!.copyWith(fontWeight: FontWeight.w600)),
      ]),
    );
  }
}
