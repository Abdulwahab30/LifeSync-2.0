import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../domain/analytics.dart';
import '../state/app_state.dart';
import 'widgets.dart';

Future<void> openExpenseForm(BuildContext context, {Expense? expense, String? categoryId}) =>
    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => ExpenseForm(expense: expense, categoryId: categoryId),
      ),
    );

/// Add or edit an expense. Built for speed: amount is focused, today and the
/// current time are preselected, and recent titles fill in one tap.
class ExpenseForm extends StatefulWidget {
  const ExpenseForm({super.key, this.expense, this.categoryId});
  final Expense? expense;

  /// Preselected category for a new expense (from the home-screen widget).
  final String? categoryId;

  @override
  State<ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<ExpenseForm> {
  late final _amount = TextEditingController(text: widget.expense == null ? '' : Formatter.inputAmount(widget.expense!.amount));
  late final _title = TextEditingController(text: widget.expense?.title ?? '');
  late final _notes = TextEditingController(text: widget.expense?.notes ?? '');
  late String _categoryId = widget.expense?.categoryId ?? widget.categoryId ?? 'food';
  late DateTime _date = dayOf(widget.expense?.occurredAt ?? DateTime.now());
  late TimeOfDay? _time = widget.expense == null
      ? TimeOfDay.now()
      : widget.expense!.hasTime
      ? TimeOfDay.fromDateTime(widget.expense!.occurredAt)
      : null;
  late PaymentMethod? _method = widget.expense?.paymentMethod;
  late bool _recurring = widget.expense?.recurring ?? false;
  String? _amountError;
  bool _saving = false;

  bool get _editing => widget.expense != null;

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _notes.dispose();
    super.dispose();
  }

  /// Most-used titles from the last 90 days, each with its latest category.
  List<(String, String)> _suggestions(AppState app) {
    final since = addDays(DateTime.now(), -90);
    final counts = <String, int>{};
    final cat = <String, String>{};
    for (final e in app.expenses) {
      if (e.occurredAt.isBefore(since)) break;
      counts[e.title] = (counts[e.title] ?? 0) + 1;
      cat.putIfAbsent(e.title, () => e.categoryId);
    }
    final top = counts.keys.toList()..sort((a, b) => counts[b]!.compareTo(counts[a]!));
    return [for (final t in top.take(6)) (t, cat[t]!)];
  }

  Future<void> _save() async {
    final amount = Formatter.parseAmount(_amount.text);
    if (amount == null) {
      setState(() => _amountError = 'Enter an amount greater than zero');
      return;
    }
    setState(() => _saving = true);
    final app = AppScope.read(context);
    final now = DateTime.now();
    final t = _time;
    final occurred = t == null ? _date : DateTime(_date.year, _date.month, _date.day, t.hour, t.minute);
    final title = _title.text.trim().isEmpty ? app.categoryName(_categoryId) : _title.text.trim();
    final notes = _notes.text.trim().isEmpty ? null : _notes.text.trim();
    final e =
        widget.expense?.copyWith(
          amount: amount,
          title: title,
          categoryId: _categoryId,
          occurredAt: occurred,
          hasTime: t != null,
          notes: () => notes,
          paymentMethod: () => _method,
          recurring: _recurring,
          updatedAt: now,
        ) ??
        Expense(
          id: AppState.newId(),
          amount: amount,
          title: title,
          categoryId: _categoryId,
          occurredAt: occurred,
          hasTime: t != null,
          notes: notes,
          paymentMethod: _method,
          recurring: _recurring,
          createdAt: now,
          updatedAt: now,
        );
    await app.saveExpense(e);
    HapticFeedback.lightImpact();
    if (mounted) Navigator.pop(context);
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(context: context, initialDate: _date, firstDate: DateTime(2000), lastDate: DateTime.now());
    if (d != null) setState(() => _date = d);
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time ?? TimeOfDay.now());
    if (t != null) setState(() => _time = t);
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = context.palette;
    final today = dayOf(DateTime.now());
    final yesterday = addDays(today, -1);
    final suggestions = _editing ? const <(String, String)>[] : _suggestions(app);

    return Atmosphere(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: IconButton(tooltip: 'Close', icon: const Icon(LucideIcons.x), onPressed: () => Navigator.pop(context)),
          title: Text(_editing ? 'Edit expense' : 'New expense'),
          // Reachable while the keyboard covers the bottom button.
          actions: [
            TextButton(onPressed: _saving ? null : _save, child: const Text('Save')),
            const SizedBox(width: 8),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            const SizedBox(height: 12),
            // Amount
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: gutter),
              child: Column(
                children: [
                  Text('Amount', style: context.text.labelMedium),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(app.settings.currency.symbol, style: context.text.headlineSmall!.copyWith(color: p.textMuted)),
                      const SizedBox(width: 8),
                      IntrinsicWidth(
                        child: TextField(
                          controller: _amount,
                          autofocus: !_editing,
                          textAlign: TextAlign.center,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
                          style: context.text.displaySmall!.copyWith(fontSize: 46),
                          cursorColor: p.accentText,
                          onChanged: (_) {
                            if (_amountError != null) setState(() => _amountError = null);
                          },
                          decoration: InputDecoration(
                            hintText: '0',
                            hintStyle: context.text.displaySmall!.copyWith(fontSize: 46, color: p.textFaint.withValues(alpha: 0.6)),
                            filled: false,
                            border: InputBorder.none,
                            enabledBorder: InputBorder.none,
                            focusedBorder: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(vertical: 6),
                            constraints: const BoxConstraints(minWidth: 60),
                          ),
                        ),
                      ),
                    ],
                  ),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    child: _amountError == null
                        ? const SizedBox(width: double.infinity)
                        : Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Text(_amountError!, style: context.text.bodySmall!.copyWith(color: p.danger)),
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            // Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: gutter),
              child: TextField(
                controller: _title,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Name',
                  hintText: 'Dinner, fuel, groceries…',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  helperText: _title.text.isEmpty ? 'Optional. The category name is used if left empty.' : null,
                  helperStyle: context.text.labelSmall,
                ),
                onChanged: (_) => setState(() {}),
              ),
            ),
            if (suggestions.isNotEmpty) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: gutter),
                  itemCount: suggestions.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final (title, cat) = suggestions[i];
                    return Pill(
                      label: title,
                      selected: _title.text == title,
                      onTap: () => setState(() {
                        _title.text = title;
                        _categoryId = app.categories.any((c) => c.id == cat) ? cat : _categoryId;
                      }),
                    );
                  },
                ),
              ),
            ],
            _FieldLabel('Category'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: gutter),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in app.categories)
                    Pill(
                      label: c.name,
                      selected: c.id == _categoryId,
                      leading: Icon(categoryIcons[c.icon], size: 16, color: c.id == _categoryId ? p.onAccent : Color(c.color)),
                      onTap: () => setState(() => _categoryId = c.id),
                    ),
                ],
              ),
            ),
            _FieldLabel('Date'),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: gutter),
              child: Row(
                children: [
                  Pill(label: 'Today', selected: _date == today, onTap: () => setState(() => _date = today)),
                  const SizedBox(width: 8),
                  Pill(label: 'Yesterday', selected: _date == yesterday, onTap: () => setState(() => _date = yesterday)),
                  const SizedBox(width: 8),
                  Pill(
                    label: _date != today && _date != yesterday ? fmt.date(_date) : 'Pick a date',
                    selected: _date != today && _date != yesterday,
                    leading: Icon(
                      LucideIcons.calendarDays,
                      size: 16,
                      color: _date != today && _date != yesterday ? p.onAccent : p.textMuted,
                    ),
                    onTap: _pickDate,
                  ),
                ],
              ),
            ),
            _FieldLabel('Time'),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: gutter),
              child: Row(
                children: [
                  Pill(
                    label: _time == null ? 'Add time' : _time!.format(context),
                    selected: false,
                    leading: Icon(LucideIcons.clock, size: 16, color: p.textMuted),
                    onTap: _pickTime,
                  ),
                  if (_time != null)
                    IconButton(
                      tooltip: 'Remove time',
                      icon: Icon(LucideIcons.x, size: 18, color: p.textMuted),
                      onPressed: () => setState(() => _time = null),
                    ),
                ],
              ),
            ),
            _FieldLabel('Payment method', optional: true),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: gutter),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in PaymentMethod.values)
                    Pill(label: m.label, selected: m == _method, onTap: () => setState(() => _method = m == _method ? null : m)),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: gutter),
              value: _recurring,
              onChanged: (v) => setState(() => _recurring = v),
              title: Text('Recurring expense', style: context.text.bodyLarge),
              subtitle: Text('Rent, internet, subscriptions, insurance', style: context.text.bodySmall),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: gutter),
              child: TextField(
                controller: _notes,
                minLines: 2,
                maxLines: 5,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Notes',
                  hintText: 'Optional',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                ),
              ),
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 8, gutter, 12),
            child: FilledButton(onPressed: _saving ? null : _save, child: Text(_editing ? 'Save changes' : 'Save expense')),
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text, {this.optional = false});
  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(gutter, 24, gutter, 10),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(text: text, style: context.text.titleSmall),
          if (optional) TextSpan(text: '  Optional', style: context.text.labelSmall),
        ],
      ),
    ),
  );
}
