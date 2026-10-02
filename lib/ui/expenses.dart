import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../domain/analytics.dart';
import '../state/app_state.dart';
import 'expense_form.dart';
import 'widgets.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  final _search = TextEditingController();
  ExpenseFilter _filter = const ExpenseFilter();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openFilters() async {
    final f = await showGlassSheet<ExpenseFilter>(context, (_) => _FilterSheet(_filter));
    if (f != null) setState(() => _filter = f);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = context.palette;
    final list = applyFilter(app.expenses, _filter, app.categoryName);
    final byDay = _filter.sort == SortOrder.newest || _filter.sort == SortOrder.oldest;
    final filtering = _filter.query.isNotEmpty || _filter.activeCount > 0;

    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverSafeArea(
          bottom: false,
          sliver: SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 18, gutter, 14),
              child: Text('Expenses', style: context.text.headlineMedium),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter),
            child: Row(children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  textInputAction: TextInputAction.search,
                  onChanged: (q) => setState(() => _filter = _filter.copyWith(query: q)),
                  decoration: InputDecoration(
                    hintText: 'Search name, category or notes',
                    prefixIcon: Icon(LucideIcons.search, size: 18, color: p.textMuted),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            icon: Icon(LucideIcons.x, size: 18, color: p.textMuted),
                            onPressed: () => setState(() {
                              _search.clear();
                              _filter = _filter.copyWith(query: '');
                            }),
                          ),
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Badge(
                isLabelVisible: _filter.activeCount > 0,
                label: Text('${_filter.activeCount}'),
                backgroundColor: p.accent,
                textColor: p.onAccent,
                child: IconButton.filledTonal(
                  tooltip: 'Filter and sort',
                  onPressed: _openFilters,
                  style: IconButton.styleFrom(
                    backgroundColor: p.field,
                    minimumSize: const Size(50, 50),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: p.hairline)),
                  ),
                  icon: Icon(LucideIcons.slidersHorizontal, size: 20, color: p.text),
                ),
              ),
            ]),
          ),
        ),
        if (app.expenses.isNotEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(gutter, 16, gutter, 0),
              child: Row(children: [
                Expanded(
                  child: Text(
                    '${list.length} ${list.length == 1 ? 'expense' : 'expenses'} · ${fmt.money(totalOf(list))}',
                    style: context.text.labelMedium,
                  ),
                ),
                Text(_filter.sort.label, style: context.text.labelSmall),
              ]),
            ),
          ),
        if (app.expenses.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              title: 'No expenses recorded yet.',
              body: 'Everything you record appears here, newest first, and stays searchable.',
              action: 'Add expense',
              onAction: () => openExpenseForm(context),
            ),
          )
        else if (list.isEmpty)
          SliverToBoxAdapter(
            child: Column(children: [
              const EmptyState(title: 'Nothing matches', body: 'Try a different search or loosen the filters.'),
              if (filtering)
                TextButton(
                  onPressed: () => setState(() {
                    _search.clear();
                    _filter = ExpenseFilter(sort: _filter.sort);
                  }),
                  child: const Text('Clear search and filters'),
                ),
            ]),
          )
        else
          ...groupedExpenseSlivers(context, list, byDay: byDay),
        const SliverToBoxAdapter(child: SizedBox(height: navClearance)),
      ],
    );
  }
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet(this.initial);
  final ExpenseFilter initial;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late ExpenseFilter f = widget.initial;
  late final _min = TextEditingController(text: f.min == null ? '' : Formatter.inputAmount(f.min!));
  late final _max = TextEditingController(text: f.max == null ? '' : Formatter.inputAmount(f.max!));

  @override
  void dispose() {
    _min.dispose();
    _max.dispose();
    super.dispose();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final r = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: now,
      initialDateRange: f.period == null ? null : DateTimeRange(start: f.period!.start, end: addDays(f.period!.end, -1)),
    );
    if (r != null) setState(() => f = f.copyWith(period: () => Period(r.start, addDays(r.end, 1))));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = context.palette;
    Widget label(String t) => Padding(
          padding: const EdgeInsets.fromLTRB(0, 22, 0, 10),
          child: Text(t, style: context.text.titleSmall),
        );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(gutter, 12, gutter, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Filter and sort', style: context.text.titleLarge)),
          TextButton(
            onPressed: () => setState(() {
              f = ExpenseFilter(query: f.query);
              _min.clear();
              _max.clear();
            }),
            child: const Text('Reset'),
          ),
        ]),
        label('Sort by'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final s in SortOrder.values)
            Pill(label: s.label, selected: f.sort == s, onTap: () => setState(() => f = f.copyWith(sort: s))),
        ]),
        label('Date range'),
        Row(children: [
          Pill(
            label: f.period == null ? 'Any date' : fmt.period(f.period!),
            selected: f.period != null,
            leading: Icon(LucideIcons.calendarDays, size: 16, color: f.period != null ? p.onAccent : p.textMuted),
            onTap: _pickRange,
          ),
          if (f.period != null)
            IconButton(
              tooltip: 'Clear date range',
              icon: Icon(LucideIcons.x, size: 18, color: p.textMuted),
              onPressed: () => setState(() => f = f.copyWith(period: () => null)),
            ),
        ]),
        label('Categories'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final c in app.categories)
            Pill(
              label: c.name,
              selected: f.categories.contains(c.id),
              leading: CategoryDot(Color(c.color)),
              onTap: () => setState(() {
                final s = {...f.categories};
                s.contains(c.id) ? s.remove(c.id) : s.add(c.id);
                f = f.copyWith(categories: s);
              }),
            ),
        ]),
        label('Payment method'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in PaymentMethod.values)
            Pill(
              label: m.label,
              selected: f.methods.contains(m),
              onTap: () => setState(() {
                final s = {...f.methods};
                s.contains(m) ? s.remove(m) : s.add(m);
                f = f.copyWith(methods: s);
              }),
            ),
        ]),
        label('Amount'),
        Row(children: [
          Expanded(child: _amountField(_min, 'Minimum')),
          Padding(padding: const EdgeInsets.symmetric(horizontal: 10), child: Text('to', style: context.text.labelMedium)),
          Expanded(child: _amountField(_max, 'Maximum')),
        ]),
        const SizedBox(height: 28),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            f.copyWith(min: () => Formatter.parseAmount(_min.text), max: () => Formatter.parseAmount(_max.text)),
          ),
          child: const Text('Show results'),
        ),
      ]),
    );
  }

  Widget _amountField(TextEditingController c, String hint) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
        decoration: InputDecoration(hintText: hint, prefixText: '${fmt.currency.symbol} '),
      );
}
