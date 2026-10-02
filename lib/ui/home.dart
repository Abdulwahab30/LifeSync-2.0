import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../domain/analytics.dart';
import '../state/app_state.dart';
import 'charts.dart';
import 'expense_form.dart';
import 'history.dart';
import 'widgets.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onSeeAll});
  final VoidCallback onSeeAll;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = context.palette;
    final now = DateTime.now();
    final month = Period.month(now);
    final s = summarize(app.expenses, month, now);
    final days = dailyTotals(app.expenses, month);
    final (before, after) = samePointLastMonth(now, now);
    final cmp = compare(app.expenses, before, after);
    final insights = monthInsights(
      app.expenses,
      now,
      money: fmt.money,
      categoryName: app.categoryName,
      monthName: fmt.monthName,
      dayName: fmt.dayLong,
    );
    final recent = app.expenses.take(6).toList();
    final todayIndex = now.day - 1;

    return CustomScrollView(slivers: [
      SliverSafeArea(
        bottom: false,
        sliver: SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 18),
            child: Row(children: [
              Image.asset('assets/logo.png', width: 26, height: 26, semanticLabel: 'LifeSync'),
              const SizedBox(width: 10),
              Text('LifeSync', style: context.text.titleMedium),
              const Spacer(),
              Text(fmt.month(now), style: context.text.labelMedium),
            ]),
          ),
        ),
      ),
      // The month at a glance: the one glass surface on this screen.
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter - 4),
          child: Glass(
            radius: 28,
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Spent in ${fmt.monthName(now)}', style: context.text.labelMedium),
              const SizedBox(height: 6),
              Semantics(
                label: 'Spent this month: ${fmt.money(s.total)}',
                excludeSemantics: true,
                child: Text(fmt.money(s.total), style: context.text.displaySmall),
              ),
              const SizedBox(height: 8),
              if (s.count > 0)
                Delta(cmp.pct, suffix: 'vs same point in ${fmt.monthName(addMonths(now, -1))}'),
              const SizedBox(height: 18),
              Bars(
                values: [for (final d in days) d.total],
                axisLabels: [for (final d in days) d.day.day == 1 || d.day.day % 7 == 1 ? '${d.day.day}' : ''],
                tipTitles: [for (final d in days) fmt.dayShort(d.day)],
                highlight: todayIndex,
                futureFrom: todayIndex + 1,
                height: 96,
                axis: false,
              ),
              const SizedBox(height: 16),
              Divider(color: p.hairline),
              const SizedBox(height: 16),
              StatRow([
                Stat('Average / day', fmt.money(s.avgPerDay.round())),
                Stat('Expenses', '${s.count}'),
                Stat(
                  'Highest day',
                  s.highestDay == null ? '–' : fmt.money(s.highestDay!.total),
                  detail: s.highestDay == null ? null : fmt.dayShort(s.highestDay!.day),
                ),
              ]),
            ]),
          ),
        ),
      ),
      if (insights.isNotEmpty) ...[
        const SliverToBoxAdapter(child: SectionLabel('This month')),
        SliverList.list(children: [
          for (final line in insights.take(3))
            Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  margin: const EdgeInsets.only(top: 9, right: 12),
                  width: 10,
                  height: 2,
                  color: p.accentText,
                ),
                Expanded(child: Text(line, style: context.text.bodyMedium!.copyWith(color: p.textMuted))),
              ]),
            ),
        ]),
      ],
      SliverToBoxAdapter(
        child: SectionLabel(
          'Recent',
          trailing: recent.isEmpty ? null : TextButton(onPressed: onSeeAll, child: const Text('See all')),
          padding: const EdgeInsets.fromLTRB(gutter, 24, gutter - 8, 2),
        ),
      ),
      if (recent.isEmpty)
        SliverToBoxAdapter(
          child: EmptyState(
            title: 'No expenses recorded yet.',
            body: 'Start with your first expense and your spending history will appear here.',
            action: 'Add expense',
            onAction: () => openExpenseForm(context),
          ),
        )
      else
        SliverList.list(children: [for (final e in recent) ExpenseRow(e, showDay: true)]),
      if (recent.isNotEmpty)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(gutter - 8, 8, gutter, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: () => openMonth(context, monthOf(now)),
                child: Text('${fmt.monthName(now)} report'),
              ),
            ),
          ),
        ),
      const SliverToBoxAdapter(child: SizedBox(height: navClearance)),
    ]);
  }
}
