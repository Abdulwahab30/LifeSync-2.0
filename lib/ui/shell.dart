import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/theme.dart';
import '../services/native.dart';
import '../services/updater.dart';
import '../state/app_state.dart';
import 'analytics.dart';
import 'expense_form.dart';
import 'expenses.dart';
import 'history.dart';
import 'home.dart';
import 'settings.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int _tab = 0;
  late final ValueNotifier<bool> _reminderTap;

  static const _tabs = [
    (LucideIcons.house, 'Home'),
    (LucideIcons.list, 'Expenses'),
    (LucideIcons.chartColumnBig, 'Analytics'),
    (LucideIcons.calendarDays, 'History'),
    (LucideIcons.settings, 'Settings'),
  ];

  @override
  void initState() {
    super.initState();
    _reminderTap = AppScope.read(context).reminders.openAddExpense;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _reminderTap.addListener(_onReminderTap);
      _onReminderTap();
      Native.addExpense.addListener(_onWidgetTap);
      _onWidgetTap();
      _checkUpdate();
    });
  }

  void _onWidgetTap() {
    final id = Native.addExpense.value;
    if (id == null || !mounted) return;
    Native.addExpense.value = null;
    final known = AppScope.read(context).categories.any((c) => c.id == id);
    openExpenseForm(context, categoryId: known ? id : null);
  }

  Future<void> _checkUpdate() async {
    final u = await checkForUpdate();
    if (u != null && mounted) showUpdateDialog(context, u);
  }

  @override
  void dispose() {
    _reminderTap.removeListener(_onReminderTap);
    Native.addExpense.removeListener(_onWidgetTap);
    super.dispose();
  }

  void _onReminderTap() {
    if (!_reminderTap.value || !mounted) return;
    _reminderTap.value = false;
    openExpenseForm(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (p.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Atmosphere(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBody: true,
          body: Stack(children: [
            IndexedStack(index: _tab, children: [
              HomeScreen(onSeeAll: () => setState(() => _tab = 1)),
              const ExpensesScreen(),
              const AnalyticsScreen(),
              const HistoryScreen(),
              const SettingsScreen(),
            ]),
            if (_tab != 4)
              Positioned(
                right: gutter,
                bottom: bottomInset + 92,
                child: _AddButton(onTap: () => openExpenseForm(context)),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: bottomInset + 10,
              child: Glass(
                strong: true,
                radius: 26,
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(children: [
                  for (final (i, (icon, label)) in _tabs.indexed)
                    Expanded(child: _NavItem(icon: icon, label: label, selected: i == _tab, onTap: () => setState(() => _tab = i))),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = selected ? p.text : p.textFaint;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(
          height: 58,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedContainer(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
              curve: Curves.easeOut,
              width: 44,
              height: 28,
              decoration: BoxDecoration(
                color: selected ? p.accent.withValues(alpha: p.dark ? 0.16 : 0.45) : Colors.transparent,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, size: 20, color: selected && p.dark ? p.accent : color),
            ),
            const SizedBox(height: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.fade,
              softWrap: false,
              style: context.text.labelSmall!.copyWith(
                fontSize: 11,
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: 'Add expense',
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: p.dark ? 0.45 : 0.15), blurRadius: 18, offset: const Offset(0, 6))],
        ),
        child: Material(
          color: p.accent,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(width: 58, height: 58, child: Icon(LucideIcons.plus, color: p.onAccent, size: 26)),
          ),
        ),
      ),
    );
  }
}

Future<void> showUpdateDialog(BuildContext context, Update u) => showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('LifeSync ${u.version} is available'),
        content: SingleChildScrollView(
          child: Text(
            [
              if (u.notes.isNotEmpty) u.notes,
              'Download the update, then open it to install. Your expenses stay as they are.',
            ].join('\n\n'),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              Native.openUrl(u.url);
            },
            child: const Text('Download'),
          ),
        ],
      ),
    );
