import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../domain/analytics.dart';
import '../state/app_state.dart';
import 'expense_detail.dart';

/// Curated icon set for categories. Keys are stored in the database.
const categoryIcons = <String, IconData>{
  'food': LucideIcons.utensils,
  'transport': LucideIcons.car,
  'shopping': LucideIcons.shoppingBag,
  'bills': LucideIcons.receipt,
  'entertainment': LucideIcons.clapperboard,
  'health': LucideIcons.heartPulse,
  'education': LucideIcons.graduationCap,
  'travel': LucideIcons.plane,
  'other': LucideIcons.circleEllipsis,
  'coffee': LucideIcons.coffee,
  'home': LucideIcons.house,
  'fuel': LucideIcons.fuel,
  'gift': LucideIcons.gift,
  'fitness': LucideIcons.dumbbell,
  'phone': LucideIcons.smartphone,
  'kids': LucideIcons.baby,
  'pets': LucideIcons.pawPrint,
  'savings': LucideIcons.coins,
  'wallet': LucideIcons.wallet,
};

class CategoryBadge extends StatelessWidget {
  const CategoryBadge(this.category, {super.key, this.size = 38});
  final Category category;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Color(category.color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: c.withValues(alpha: context.palette.dark ? 0.14 : 0.22),
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      child: Icon(
        categoryIcons[category.icon] ?? LucideIcons.circleEllipsis,
        size: size * 0.47,
        color: context.palette.dark ? c : Color.lerp(c, Colors.black, 0.45),
      ),
    );
  }
}

class CategoryDot extends StatelessWidget {
  const CategoryDot(this.color, {super.key, this.size = 8});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) =>
      Container(width: size, height: size, decoration: BoxDecoration(color: color, shape: BoxShape.circle));
}

/// A single expense as a list row. Not a card: separators and spacing do the work.
class ExpenseRow extends StatelessWidget {
  const ExpenseRow(this.expense, {super.key, this.showDay = false});
  final Expense expense;

  /// Prefix the subtitle with "Today", "Yesterday", or the date.
  final bool showDay;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = context.palette;
    final cat = app.category(expense.categoryId);
    final parts = [
      cat.name,
      if (showDay) fmt.relativeDay(expense.occurredAt),
      if (expense.hasTime) fmt.time(expense.occurredAt),
    ];
    return Semantics(
      button: true,
      label: '${expense.title}, ${parts.join(', ')}, ${fmt.money(expense.amount)}',
      excludeSemantics: true,
      child: InkWell(
        onTap: () => showExpenseDetail(context, expense),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter, vertical: 11),
          child: Row(
            children: [
              CategoryBadge(cat),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Flexible(
                        child: Text(expense.title,
                            style: context.text.bodyLarge!.copyWith(fontWeight: FontWeight.w500, height: 1.3),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ),
                      if (expense.recurring) ...[
                        const SizedBox(width: 6),
                        Icon(LucideIcons.repeat, size: 13, color: p.textFaint),
                      ],
                    ]),
                    const SizedBox(height: 2),
                    Text(parts.join(' · '),
                        style: context.text.bodySmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(fmt.money(expense.amount, negative: true),
                  style: context.text.bodyLarge!.copyWith(fontWeight: FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Expenses grouped under day headings, newest day first, as slivers.
List<Widget> groupedExpenseSlivers(BuildContext context, List<Expense> list, {bool byDay = true}) {
  if (!byDay) {
    return [
      SliverList.separated(
        itemCount: list.length,
        itemBuilder: (_, i) => ExpenseRow(list[i], showDay: true),
        separatorBuilder: (_, _) => const _Separator(),
      ),
    ];
  }
  final groups = <DateTime, List<Expense>>{};
  for (final e in list) {
    groups.putIfAbsent(dayOf(e.occurredAt), () => []).add(e);
  }
  return [
    for (final MapEntry(key: day, value: items) in groups.entries) ...[
      SliverToBoxAdapter(child: DayHeader(day: day, total: totalOf(items))),
      SliverList.separated(
        itemCount: items.length,
        itemBuilder: (_, i) => ExpenseRow(items[i]),
        separatorBuilder: (_, _) => const _Separator(),
      ),
    ],
  ];
}

class _Separator extends StatelessWidget {
  const _Separator();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.only(left: gutter + 38 + 14, right: gutter),
        child: Divider(),
      );
}

class DayHeader extends StatelessWidget {
  const DayHeader({super.key, required this.day, required this.total});
  final DateTime day;
  final int total;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(gutter, 22, gutter, 6),
        child: Row(children: [
          Expanded(child: Text(fmt.relativeDay(day), style: context.text.titleSmall)),
          Text(fmt.money(total), style: context.text.labelMedium),
        ]),
      );
}

class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing, this.padding});
  final String text;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Padding(
        padding: padding ?? const EdgeInsets.fromLTRB(gutter, 32, gutter, 10),
        child: Row(children: [
          Expanded(child: Semantics(header: true, child: Text(text, style: context.text.titleMedium))),
          ?trailing,
        ]),
      );
}

/// Label above a value; used in summary rows.
class Stat extends StatelessWidget {
  const Stat(this.label, this.value, {super.key, this.detail});
  final String label;
  final String value;
  final String? detail;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: context.text.labelMedium),
          const SizedBox(height: 4),
          Text(value, style: context.text.titleMedium, maxLines: 1, overflow: TextOverflow.ellipsis),
          if (detail != null) ...[
            const SizedBox(height: 1),
            Text(detail!, style: context.text.labelSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
          ],
        ],
      );
}

/// Row of stats separated by hairlines.
class StatRow extends StatelessWidget {
  const StatRow(this.stats, {super.key});
  final List<Stat> stats;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
        child: Row(children: [
          for (var i = 0; i < stats.length; i++) ...[
            if (i > 0) VerticalDivider(color: context.palette.hairline, width: 28),
            Expanded(child: stats[i]),
          ],
        ]),
      );
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.title, required this.body, this.action, this.onAction});
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(gutter + 12, 48, gutter + 12, 48),
        child: Column(children: [
          Text(title, style: context.text.titleMedium, textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(body,
              style: context.text.bodyMedium!.copyWith(color: context.palette.textMuted),
              textAlign: TextAlign.center),
          if (action != null) ...[
            const SizedBox(height: 22),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(LucideIcons.plus, size: 18),
              label: Text(action!),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 48), padding: const EdgeInsets.symmetric(horizontal: 22)),
            ),
          ],
        ]),
      );
}

/// Horizontally scrolling single-choice pills.
class Pills<T> extends StatelessWidget {
  const Pills({super.key, required this.values, required this.selected, required this.label, required this.onSelected, this.padding});
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: padding ?? const EdgeInsets.symmetric(horizontal: gutter),
        child: Row(children: [
          for (final v in values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Pill(label: label(v), selected: v == selected, onTap: () => onSelected(v)),
            ),
        ]),
      );
}

class Pill extends StatelessWidget {
  const Pill({super.key, required this.label, required this.selected, required this.onTap, this.leading});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? p.accent : p.field,
        shape: StadiumBorder(side: BorderSide(color: selected ? p.accent : p.hairline)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Padding(
              padding: EdgeInsets.fromLTRB(leading == null ? 16 : 12, 9, 16, 9),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                Text(label,
                    style: context.text.labelLarge!.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: selected ? p.onAccent : p.text,
                    )),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two-to-four option toggle with a sliding glass thumb.
class Segmented<T> extends StatelessWidget {
  const Segmented({super.key, required this.values, required this.selected, required this.label, required this.onSelected});
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final index = values.indexOf(selected);
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: p.field, borderRadius: BorderRadius.circular(14), border: Border.all(color: p.hairline)),
      child: LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth / values.length;
        return Stack(children: [
          AnimatedPositioned(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            left: w * index,
            width: w,
            top: 0,
            bottom: 0,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.dark ? const Color(0x1FFFFFFF) : Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: p.dark ? null : const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 1))],
              ),
            ),
          ),
          Row(children: [
            for (final v in values)
              Expanded(
                child: Semantics(
                  selected: v == selected,
                  button: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => onSelected(v),
                    child: Center(
                      child: Text(label(v),
                          style: context.text.labelLarge!.copyWith(
                            fontSize: 14,
                            color: v == selected ? p.text : p.textMuted,
                          )),
                    ),
                  ),
                ),
              ),
          ]),
        ]);
      }),
    );
  }
}

/// Bottom sheet on strong glass with a drag handle.
Future<T?> showGlassSheet<T>(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: context.palette.dark ? 0.5 : 0.25),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: Glass(
          strong: true,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 10),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(color: ctx.palette.textFaint.withValues(alpha: 0.5), borderRadius: BorderRadius.circular(2)),
              ),
              Flexible(child: builder(ctx)),
            ]),
          ),
        ),
      ),
    );

/// Up/down change label with an arrow, so meaning never relies on colour alone.
class Delta extends StatelessWidget {
  const Delta(this.pct, {super.key, this.suffix, this.style, this.empty = 'Nothing earlier to compare'});
  final double? pct;

  /// Shown when there is no base to compare against.
  final String empty;
  final String? suffix;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final base = style ?? context.text.labelMedium!;
    if (pct == null) return Text(empty, style: base);
    final flat = pct!.abs() < 0.5;
    final color = flat ? p.textMuted : (pct! > 0 ? p.up : p.down);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      if (!flat) Icon(pct! > 0 ? LucideIcons.arrowUpRight : LucideIcons.arrowDownRight, size: 15, color: color),
      if (!flat) const SizedBox(width: 3),
      Flexible(
        child: Text(
          '${flat ? 'Same' : fmt.pct(pct)}${suffix == null ? '' : ' $suffix'}',
          style: base.copyWith(color: color),
          overflow: TextOverflow.ellipsis,
        ),
      ),
    ]);
  }
}
