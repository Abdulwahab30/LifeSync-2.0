import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../state/app_state.dart';
import 'expense_form.dart';
import 'widgets.dart';

Future<void> showExpenseDetail(BuildContext context, Expense expense) =>
    showGlassSheet(context, (_) => _ExpenseDetail(expense));

class _ExpenseDetail extends StatelessWidget {
  const _ExpenseDetail(this.expense);
  final Expense expense;

  Future<void> _delete(BuildContext context) async {
    final app = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete this expense?'),
        content: Text('${expense.title} · ${fmt.money(expense.amount)} will be removed from your records and totals.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: ctx.palette.text),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: ctx.palette.danger),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    Navigator.pop(context);
    await app.deleteExpense(expense.id);
    messenger.showSnackBar(SnackBar(
      content: Text('Deleted ${expense.title}'),
      persist: false, // Flutter keeps action snackbars on screen by default
      action: SnackBarAction(label: 'Undo', onPressed: () => app.saveExpense(expense)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = context.palette;
    final cat = app.category(expense.categoryId);
    final rows = <(String, String)>[
      ('Category', cat.name),
      ('Date', fmt.dayLong(expense.occurredAt)),
      if (expense.hasTime) ('Time', fmt.time(expense.occurredAt)),
      if (expense.paymentMethod != null) ('Payment', expense.paymentMethod!.label),
      if (expense.recurring) ('Recurring', 'Yes'),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          CategoryBadge(cat, size: 44),
          const SizedBox(width: 14),
          Expanded(child: Text(expense.title, style: context.text.titleLarge, maxLines: 2, overflow: TextOverflow.ellipsis)),
        ]),
        const SizedBox(height: 20),
        Text(fmt.money(expense.amount), style: context.text.displaySmall),
        const SizedBox(height: 18),
        const Divider(),
        for (final (label, value) in rows)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(children: [
              SizedBox(width: 104, child: Text(label, style: context.text.labelMedium)),
              Expanded(child: Text(value, style: context.text.bodyMedium)),
            ]),
          ),
        if (expense.notes != null) ...[
          const Divider(),
          const SizedBox(height: 12),
          Text('Notes', style: context.text.labelMedium),
          const SizedBox(height: 4),
          Text(expense.notes!, style: context.text.bodyMedium),
        ],
        const SizedBox(height: 26),
        Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _delete(context),
              icon: const Icon(LucideIcons.trash2, size: 18),
              label: const Text('Delete'),
              style: OutlinedButton.styleFrom(
                foregroundColor: p.danger,
                minimumSize: const Size.fromHeight(52),
                side: BorderSide(color: p.danger.withValues(alpha: 0.4)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              onPressed: () {
                Navigator.pop(context);
                openExpenseForm(context, expense: expense);
              },
              icon: const Icon(LucideIcons.pencil, size: 18),
              label: const Text('Edit'),
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        Text('Added ${fmt.date(expense.createdAt)}'
            '${expense.updatedAt.difference(expense.createdAt).inSeconds > 1 ? ' · edited ${fmt.date(expense.updatedAt)}' : ''}',
            style: context.text.labelSmall),
      ]),
    );
  }
}
