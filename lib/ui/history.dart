import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../domain/analytics.dart';
import '../state/app_state.dart';
import 'charts.dart';
import 'settings.dart' show showExportSheet;
import 'widgets.dart';

Future<void> openMonth(BuildContext context, DateTime month) => Navigator.of(context, rootNavigator: true)
    .push(MaterialPageRoute(builder: (_) => MonthScreen(month: monthOf(month))));

enum _HistoryView { months, calendar }

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _HistoryView _view = _HistoryView.months;

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(slivers: [
      SliverSafeArea(
        bottom: false,
        sliver: SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 18, gutter, 14),
            child: Text('History', style: context.text.headlineMedium),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter),
          child: Segmented(
            values: _HistoryView.values,
            selected: _view,
            label: (v) => v == _HistoryView.months ? 'Months' : 'Calendar',
            onSelected: (v) => setState(() => _view = v),
          ),
        ),
      ),
      if (_view == _HistoryView.months) const _MonthList() else const SliverToBoxAdapter(child: _Calendar()),
      const SliverToBoxAdapter(child: SizedBox(height: navClearance)),
    ]);
  }
}

class _MonthList extends StatelessWidget {
  const _MonthList();

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = context.palette;
    final now = DateTime.now();
    final months = historyMonths(app.expenses, now);
    final totals = [
      for (final m in months)
        if (inPeriod(app.expenses, Period.month(m)) case final items) MonthTotal(m, totalOf(items), items.length),
    ];
    final maxTotal = totals.fold(0, (s, t) => math.max(s, t.total));

    return SliverPadding(
      padding: const EdgeInsets.only(top: 10),
      sliver: SliverList.separated(
        itemCount: totals.length,
        separatorBuilder: (_, _) => const Padding(padding: EdgeInsets.symmetric(horizontal: gutter), child: Divider()),
        itemBuilder: (context, i) {
          final t = totals[i];
          final current = t.month == monthOf(now);
          return InkWell(
            onTap: () => openMonth(context, t.month),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 16, gutter, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Row(children: [
                        Text(fmt.month(t.month), style: context.text.titleMedium),
                        if (current) ...[
                          const SizedBox(width: 8),
                          Text('In progress', style: context.text.labelSmall!.copyWith(color: p.accentText)),
                        ],
                      ]),
                      const SizedBox(height: 3),
                      Text('${t.count} ${t.count == 1 ? 'expense' : 'expenses'}', style: context.text.bodySmall),
                    ]),
                  ),
                  Text(fmt.money(t.total), style: context.text.titleMedium),
                  const SizedBox(width: 6),
                  Icon(LucideIcons.chevronRight, size: 18, color: p.textFaint),
                ]),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: maxTotal == 0 ? 0 : t.total / maxTotal,
                    minHeight: 3,
                    backgroundColor: p.hairline,
                    color: p.chart.withValues(alpha: current ? 1 : 0.6),
                  ),
                ),
              ]),
            ),
          );
        },
      ),
    );
  }
}

class _Calendar extends StatefulWidget {
  const _Calendar();

  @override
  State<_Calendar> createState() => _CalendarState();
}

class _CalendarState extends State<_Calendar> {
  DateTime _month = monthOf(DateTime.now());
  DateTime? _selected = dayOf(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final today = dayOf(DateTime.now());
    final days = dailyTotals(app.expenses, Period.month(_month));
    final maxDay = days.fold(0, (s, d) => math.max(s, d.total));
    final lead = _month.weekday - 1; // Monday-first grid
    final canGoForward = _month.isBefore(monthOf(today));
    final selectedItems = _selected == null
        ? const <Expense>[]
        : app.expenses.where((e) => dayOf(e.occurredAt) == _selected).toList().reversed.toList();

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(gutter - 8, 18, gutter - 8, 6),
        child: Row(children: [
          IconButton(
            tooltip: 'Previous month',
            icon: const Icon(LucideIcons.chevronLeft),
            onPressed: () => setState(() {
              _month = addMonths(_month, -1);
              _selected = null;
            }),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => openMonth(context, _month),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: [
                  Text(fmt.month(_month), style: context.text.titleMedium),
                  Text(fmt.money(days.fold(0, (s, d) => s + d.total)), style: context.text.labelMedium),
                ]),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            icon: const Icon(LucideIcons.chevronRight),
            onPressed: canGoForward
                ? () => setState(() {
                      _month = addMonths(_month, 1);
                      _selected = null;
                    })
                : null,
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: gutter - 4),
        child: Column(children: [
          Row(children: [
            for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(child: Center(child: Text(d, style: context.text.labelSmall))),
          ]),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 0.78,
            children: [
              for (var i = 0; i < lead; i++) const SizedBox.shrink(),
              for (final d in days) _dayCell(context, d, maxDay, today),
            ],
          ),
        ]),
      ),
      if (_selected != null) ...[
        DayHeader(day: _selected!, total: totalOf(selectedItems)),
        if (selectedItems.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 4, gutter, 0),
            child: Text('No expenses on this day.', style: context.text.bodySmall),
          )
        else
          for (final e in selectedItems) ExpenseRow(e),
      ] else
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 20, gutter, 0),
          child: Text('Select a day to see its expenses.', style: context.text.bodySmall, textAlign: TextAlign.center),
        ),
    ]);
  }

  Widget _dayCell(BuildContext context, DayTotal d, int maxDay, DateTime today) {
    final p = context.palette;
    final future = d.day.isAfter(today);
    final selected = d.day == _selected;
    final intensity = maxDay == 0 || d.total == 0 ? 0.0 : 0.12 + 0.38 * (d.total / maxDay);
    return Semantics(
      button: true,
      selected: selected,
      label: '${fmt.dayLong(d.day)}, ${d.total == 0 ? 'no spending' : '${fmt.money(d.total)}, ${d.count} expenses'}',
      excludeSemantics: true,
      child: Material(
        color: future ? Colors.transparent : p.chart.withValues(alpha: intensity * (p.dark ? 0.75 : 0.6)),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: selected
              ? BorderSide(color: p.accentText, width: 1.5)
              : d.day == today
                  ? BorderSide(color: p.textFaint)
                  : BorderSide.none,
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: future ? null : () => setState(() => _selected = d.day),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(2, 7, 2, 5),
            child: Column(children: [
              Text('${d.day.day}',
                  style: context.text.bodyMedium!.copyWith(
                    fontWeight: d.day == today ? FontWeight.w700 : FontWeight.w500,
                    color: future ? p.textFaint.withValues(alpha: 0.5) : p.text,
                  )),
              const Spacer(),
              if (d.total > 0)
                FittedBox(
                  child: Text(fmt.compactBare(d.total), style: context.text.labelSmall!.copyWith(fontSize: 11, color: p.textMuted)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Complete report for one month. Past months stay fully readable forever.
class MonthScreen extends StatelessWidget {
  const MonthScreen({super.key, required this.month});
  final DateTime month;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final now = DateTime.now();
    final period = Period.month(month);
    final items = inPeriod(app.expenses, period);
    final s = summarize(app.expenses, period, now);
    final days = dailyTotals(app.expenses, period);
    final current = month == monthOf(now);
    final (before, after) = samePointLastMonth(month, now);
    final cmp = compare(app.expenses, before, after);
    final prevName = fmt.monthName(addMonths(month, -1));

    return Atmosphere(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: Text(fmt.month(month)),
          actions: [
            if (items.isNotEmpty)
              IconButton(
                tooltip: 'Export this month',
                icon: const Icon(LucideIcons.share),
                onPressed: () => showExportSheet(context, initial: period),
              ),
          ],
        ),
        body: CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(current ? 'Spent so far' : 'Total spent', style: context.text.labelMedium),
                const SizedBox(height: 6),
                Text(fmt.money(s.total), style: context.text.displaySmall),
                const SizedBox(height: 8),
                if (items.isNotEmpty)
                  Delta(cmp.pct, suffix: current ? 'vs same point in $prevName' : 'vs $prevName'),
                const SizedBox(height: 22),
                StatRow([
                  Stat('Average / day', fmt.money(s.avgPerDay.round())),
                  Stat('Transactions', '${s.count}'),
                  Stat('Largest', s.largest == null ? '–' : fmt.money(s.largest!.amount), detail: s.largest?.title),
                ]),
              ]),
            ),
          ),
          if (items.isEmpty)
            const SliverToBoxAdapter(
              child: EmptyState(title: 'No expenses this month', body: 'Expenses dated in this month will appear here.'),
            )
          else ...[
            const SliverToBoxAdapter(child: SectionLabel('Daily spending')),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: gutter - 4),
                child: Bars(
                  values: [for (final d in days) d.total],
                  axisLabels: dayAxisLabels([for (final d in days) d.day]),
                  tipTitles: [for (final d in days) fmt.dayShort(d.day)],
                  futureFrom: current ? now.day : null,
                  highlight: s.highestDay == null ? null : s.highestDay!.day.day - 1,
                ),
              ),
            ),
            if (s.highestDay != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(gutter, 10, gutter, 0),
                  child: Text('Highest: ${fmt.dayLong(s.highestDay!.day)}, ${fmt.money(s.highestDay!.total)}',
                      style: context.text.labelMedium),
                ),
              ),
            const SliverToBoxAdapter(child: SectionLabel('Categories')),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: gutter),
                child: CategoryBreakdown(totals: categoryTotals(items), categoryOf: app.category),
              ),
            ),
            const SliverToBoxAdapter(child: SectionLabel('All expenses', padding: EdgeInsets.fromLTRB(gutter, 32, gutter, 0))),
            ...groupedExpenseSlivers(context, items),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 48)),
        ]),
      ),
    );
  }
}
