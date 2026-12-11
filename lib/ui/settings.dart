import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../domain/analytics.dart';
import '../services/data_transfer.dart';
import '../services/native.dart';
import '../services/updater.dart';
import '../state/app_state.dart';
import 'shell.dart' show showUpdateDialog;
import 'widgets.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final s = app.settings;
    final p = context.palette;
    final time = TimeOfDay(hour: s.reminderHour, minute: s.reminderMinute);

    return ListView(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top, bottom: navClearance),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 18, gutter, 0),
          child: Text('Settings', style: context.text.headlineMedium),
        ),
        const SectionLabel('Appearance'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter),
          child: Segmented(
            values: AppThemeMode.values,
            selected: s.themeMode,
            label: (m) => switch (m) {
              AppThemeMode.system => 'System',
              AppThemeMode.light => 'Light',
              AppThemeMode.dark => 'Dark',
            },
            onSelected: (m) => app.updateSettings(s.copyWith(themeMode: m)),
          ),
        ),
        const SectionLabel('Currency'),
        _Row(
          icon: LucideIcons.coins,
          title: s.currency.name,
          value: '${s.currency.code} · ${s.currency.symbol}',
          onTap: () async {
            final c = await pickCurrency(context, s.currencyCode);
            if (c != null) app.updateSettings(s.copyWith(currencyCode: c.code));
          },
        ),
        const SectionLabel('Daily reminder'),
        SwitchListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: gutter),
          secondary: Icon(LucideIcons.bell, color: p.textMuted, size: 20),
          title: Text('Remind me to record expenses', style: context.text.bodyLarge),
          value: s.reminderEnabled,
          onChanged: (on) async {
            if (on && !await app.reminders.requestPermission()) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(const SnackBar(content: Text('Notifications are blocked. Allow them for LifeSync in system settings.')));
              }
              return;
            }
            app.updateSettings(s.copyWith(reminderEnabled: on));
          },
        ),
        if (s.reminderEnabled) ...[
          _Row(
            icon: LucideIcons.clock,
            title: 'Time',
            value: time.format(context),
            onTap: () async {
              final t = await showTimePicker(context: context, initialTime: time);
              if (t != null) app.updateSettings(s.copyWith(reminderHour: t.hour, reminderMinute: t.minute));
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 4),
            child: Text(s.reminderDays.length == 7 ? 'Every day' : 'Days', style: context.text.labelMedium),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter - 4, vertical: 6),
            child: Row(
              children: [
                for (final (i, d) in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'].indexed)
                  Expanded(
                    child: _DayToggle(
                      label: d,
                      semantic: const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][i],
                      selected: s.reminderDays.contains(i + 1),
                      onTap: () {
                        final days = {...s.reminderDays};
                        days.contains(i + 1) ? days.remove(i + 1) : days.add(i + 1);
                        if (days.isNotEmpty) app.updateSettings(s.copyWith(reminderDays: days));
                      },
                    ),
                  ),
              ],
            ),
          ),
          _Row(
            icon: LucideIcons.messageSquareText,
            title: 'Message',
            value: s.reminderMessage,
            onTap: () async {
              final m = await showGlassSheet<String>(
                context,
                (ctx) => ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  children: [
                    for (final msg in reminderMessages)
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                        title: Text(msg, style: ctx.text.bodyLarge),
                        trailing: msg == s.reminderMessage ? Icon(LucideIcons.check, color: ctx.palette.accentText, size: 20) : null,
                        onTap: () => Navigator.pop(ctx, msg),
                      ),
                  ],
                ),
              );
              if (m != null) app.updateSettings(s.copyWith(reminderMessage: m));
            },
          ),
        ],
        const SectionLabel('Categories'),
        _Row(
          icon: LucideIcons.shapes,
          title: 'Manage categories',
          value: '${app.categories.length}',
          onTap: () => Navigator.of(context, rootNavigator: true).push(MaterialPageRoute(builder: (_) => const CategoriesScreen())),
        ),
        const SectionLabel('Data'),
        _Row(icon: LucideIcons.download, title: 'Export expenses', value: 'CSV or JSON', onTap: () => showExportSheet(context)),
        if (Platform.isAndroid)
          _Row(
            icon: LucideIcons.folderSync,
            title: 'Automatic backup',
            value: app.backupFolder == null ? 'Off' : 'On',
            onTap: () => chooseBackupFolder(context),
          ),
        _Row(icon: LucideIcons.upload, title: 'Restore from backup', value: 'JSON', onTap: () => showRestoreSheet(context)),
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 10, gutter, 0),
          child: Text(
            'Your expenses are stored only on this device. Turn on automatic backup and pick a folder in your '
            'phone storage (e.g. Documents/LifeSync): LifeSync saves a copy there every day you make changes, and the '
            'folder survives uninstalling. To keep a copy in Google Drive, export a JSON backup and share it to Drive.',
            style: context.text.bodySmall,
          ),
        ),
        const SectionLabel('About'),
        _Row(
          icon: LucideIcons.info,
          title: 'LifeSync',
          value: Native.version.isEmpty ? null : 'Version ${Native.version}',
          onTap: Platform.isAndroid ? () => _checkUpdate(context) : null,
        ),
      ],
    );
  }

  Future<void> _checkUpdate(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(const SnackBar(content: Text('Checking for updates…')));
    final u = await checkForUpdate();
    messenger.hideCurrentSnackBar();
    if (!context.mounted) return;
    if (u == null) {
      messenger.showSnackBar(const SnackBar(content: Text("You're on the latest version (or offline).")));
    } else {
      showUpdateDialog(context, u);
    }
  }
}

// ---------------------------------------------------------------------------
// Backup & restore
// ---------------------------------------------------------------------------

/// Asks for a folder and makes it the automatic-backup folder. Returns it,
/// or null if the user cancelled.
Future<String?> chooseBackupFolder(BuildContext context) async {
  final app = AppScope.read(context);
  final messenger = ScaffoldMessenger.of(context);
  final folder = await Native.pickFolder();
  if (folder == null) return null;
  await app.setBackupFolder(folder);
  final name = await Native.folderName(folder).catchError((_) => null);
  messenger.showSnackBar(SnackBar(content: Text('Backing up to ${name ?? 'the chosen folder'} automatically.')));
  return folder;
}

Future<void> showRestoreSheet(BuildContext context) => showGlassSheet(context, (_) => const _RestoreSheet());

class _RestoreSheet extends StatefulWidget {
  const _RestoreSheet();

  @override
  State<_RestoreSheet> createState() => _RestoreSheetState();
}

class _RestoreSheetState extends State<_RestoreSheet> {
  List<({String name, String uri, DateTime modified})>? _found;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _scan();
  }

  Future<void> _scan() async {
    final folder = AppScope.read(context).backupFolder;
    if (folder == null) return setState(() => _found = const []);
    try {
      final found = await listBackups(folder);
      if (mounted) setState(() => _found = found);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _found = const [];
        _error = 'The backup folder can no longer be opened. Pick it again.';
      });
    }
  }

  Future<void> _pickFolder() async {
    if (await chooseBackupFolder(context) == null || !mounted) return;
    setState(() {
      _found = null;
      _error = null;
    });
    await _scan();
  }

  Future<void> _restore(Future<Backup?> Function() load) async {
    final app = AppScope.read(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final data = await load();
      if (data == null) return;
      final n = await app.import(data.$1, data.$2);
      if (mounted) Navigator.pop(context);
      messenger.showSnackBar(SnackBar(content: Text('Restored $n ${n == 1 ? 'expense' : 'expenses'}.')));
    } on FormatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('That file could not be read.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final found = _found;
    final hasFolder = AppScope.of(context).backupFolder != null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(gutter, 16, gutter, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Restore from backup', style: context.text.titleLarge),
          const SizedBox(height: 6),
          Text('Restoring adds the backup\'s expenses to what is already here; nothing is deleted.', style: context.text.bodySmall),
          const SizedBox(height: 16),
          if (Platform.isAndroid) ...[
            if (found == null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (found.isNotEmpty) ...[
              Text('Found in your backup folder', style: context.text.titleSmall),
              for (final b in found.take(10))
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  enabled: !_busy,
                  leading: Icon(LucideIcons.fileJson, color: p.textMuted, size: 20),
                  title: Text(b.name, style: context.text.bodyLarge, maxLines: 1, overflow: TextOverflow.ellipsis),
                  subtitle: Text(DateFormat('d MMM yyyy, HH:mm').format(b.modified), style: context.text.bodySmall),
                  onTap: () => _restore(() async => parseBackup(await Native.read(b.uri))),
                ),
            ] else
              Text(
                _error ??
                    (hasFolder
                        ? 'No backups in your backup folder yet.'
                        : 'Pick the folder you back up to (e.g. Documents/LifeSync) and LifeSync will list the backups in it.'),
                style: context.text.bodyMedium,
              ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy ? null : _pickFolder,
              icon: const Icon(LucideIcons.folderSearch, size: 18),
              label: Text(hasFolder ? 'Look in another folder' : 'Choose backup folder'),
            ),
            const SizedBox(height: 8),
          ],
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _restore(pickBackup),
            icon: const Icon(LucideIcons.hardDrive, size: 18),
            label: const Text('Browse files (Downloads, Google Drive…)'),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.value, this.onTap});
  final IconData icon;
  final String title;
  final String? value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: gutter, vertical: 10),
          child: Row(
            children: [
              Icon(icon, size: 20, color: p.textMuted),
              const SizedBox(width: 16),
              Expanded(child: Text(title, style: context.text.bodyLarge)),
              if (value != null)
                Flexible(
                  child: Text(
                    value!,
                    style: context.text.bodySmall,
                    textAlign: TextAlign.right,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              if (onTap != null) ...[const SizedBox(width: 6), Icon(LucideIcons.chevronRight, size: 18, color: p.textFaint)],
            ],
          ),
        ),
      ),
    );
  }
}

class _DayToggle extends StatelessWidget {
  const _DayToggle({required this.label, required this.semantic, required this.selected, required this.onTap});
  final String label;
  final String semantic;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: semantic,
      selected: selected,
      button: true,
      excludeSemantics: true,
      child: Center(
        child: Material(
          color: selected ? p.accent : p.field,
          shape: CircleBorder(side: BorderSide(color: selected ? p.accent : p.hairline)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Center(
                child: Text(label, style: context.text.labelLarge!.copyWith(color: selected ? p.onAccent : p.textMuted)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

Future<Currency?> pickCurrency(BuildContext context, String current) => showGlassSheet<Currency>(
  context,
  (ctx) => ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.symmetric(vertical: 12),
    children: [
      for (final c in currencies)
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          leading: SizedBox(width: 40, child: Text(c.symbol, style: ctx.text.titleMedium)),
          title: Text(c.name, style: ctx.text.bodyLarge),
          subtitle: Text(c.code, style: ctx.text.bodySmall),
          trailing: c.code == current ? Icon(LucideIcons.check, color: ctx.palette.accentText, size: 20) : null,
          onTap: () => Navigator.pop(ctx, c),
        ),
    ],
  ),
);

// ---------------------------------------------------------------------------
// Export
// ---------------------------------------------------------------------------

Future<void> showExportSheet(BuildContext context, {Period? initial}) => showGlassSheet(context, (_) => _ExportSheet(initial: initial));

enum _Scope { thisMonth, lastMonth, custom, everything }

class _ExportSheet extends StatefulWidget {
  const _ExportSheet({this.initial});
  final Period? initial;

  @override
  State<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends State<_ExportSheet> {
  late _Scope _scope;
  Period? _custom;
  ExportFormat _format = ExportFormat.csv;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final i = widget.initial;
    _scope = i == null
        ? _Scope.thisMonth
        : i == Period.month(now)
        ? _Scope.thisMonth
        : i == Period.month(addMonths(now, -1))
        ? _Scope.lastMonth
        : _Scope.custom;
    if (_scope == _Scope.custom) _custom = i;
  }

  Period? _period(DateTime now) => switch (_scope) {
    _Scope.thisMonth => Period.month(now),
    _Scope.lastMonth => Period.month(addMonths(now, -1)),
    _Scope.custom => _custom,
    _Scope.everything => null,
  };

  String _scopeLabel(_Scope s) => switch (s) {
    _Scope.thisMonth => 'This month',
    _Scope.lastMonth => 'Last month',
    _Scope.custom => _custom == null || _scope != _Scope.custom ? 'Date range' : fmt.period(_custom!),
    _Scope.everything => 'Everything',
  };

  Future<void> _pickRange() async {
    final r = await showDateRangePicker(context: context, firstDate: DateTime(2000), lastDate: DateTime.now());
    if (r != null) {
      setState(() {
        _custom = Period(r.start, addDays(r.end, 1));
        _scope = _Scope.custom;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final now = DateTime.now();
    final period = _period(now);
    final items = period == null ? app.expenses : inPeriod(app.expenses, period);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(gutter, 16, gutter, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Export expenses', style: context.text.titleLarge),
          const SizedBox(height: 20),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in _Scope.values)
                Pill(
                  label: _scopeLabel(s),
                  selected: _scope == s,
                  onTap: () => s == _Scope.custom ? _pickRange() : setState(() => _scope = s),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Segmented(
            values: ExportFormat.values,
            selected: _format,
            label: (f) => f == ExportFormat.csv ? 'CSV (spreadsheet)' : 'JSON (backup)',
            onSelected: (f) => setState(() => _format = f),
          ),
          const SizedBox(height: 14),
          Text(
            '${items.length} ${items.length == 1 ? 'expense' : 'expenses'} · ${fmt.money(totalOf(items))}',
            style: context.text.labelMedium,
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: items.isEmpty || _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    try {
                      await exportExpenses(
                        expenses: items.reversed.toList(),
                        categories: app.categories,
                        currency: app.settings.currency,
                        format: _format,
                        label: period == null ? 'all expenses' : fmt.period(period),
                      );
                    } finally {
                      if (mounted) setState(() => _busy = false);
                    }
                  },
            child: Text(items.isEmpty ? 'Nothing to export' : 'Export'),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Categories
// ---------------------------------------------------------------------------

class CategoriesScreen extends StatelessWidget {
  const CategoriesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final counts = <String, int>{};
    for (final e in app.expenses) {
      counts[e.categoryId] = (counts[e.categoryId] ?? 0) + 1;
    }
    return Atmosphere(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Categories'),
          actions: [
            IconButton(
              tooltip: 'New category',
              icon: const Icon(LucideIcons.plus),
              onPressed: () => showGlassSheet(context, (_) => const _CategoryEditor()),
            ),
          ],
        ),
        body: ListView.separated(
          padding: const EdgeInsets.only(top: 8, bottom: 40),
          itemCount: app.categories.length,
          separatorBuilder: (_, _) => const Padding(
            padding: EdgeInsets.only(left: gutter + 52),
            child: Divider(),
          ),
          itemBuilder: (context, i) {
            final c = app.categories[i];
            final n = counts[c.id] ?? 0;
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: gutter, vertical: 4),
              leading: CategoryBadge(c),
              title: Text(c.name, style: context.text.bodyLarge),
              subtitle: Text('$n ${n == 1 ? 'expense' : 'expenses'}', style: context.text.bodySmall),
              trailing: Icon(LucideIcons.chevronRight, size: 18, color: context.palette.textFaint),
              onTap: () => showGlassSheet(context, (_) => _CategoryEditor(category: c, expenseCount: n)),
            );
          },
        ),
      ),
    );
  }
}

class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({this.category, this.expenseCount = 0});
  final Category? category;
  final int expenseCount;

  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  late final _name = TextEditingController(text: widget.category?.name ?? '');
  late String _icon = widget.category?.icon ?? 'wallet';
  late int _color = widget.category?.color ?? categoryPalette.first;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final app = AppScope.read(context);
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _error = 'Give the category a name');
    if (app.categories.any((c) => c.id != widget.category?.id && c.name.toLowerCase() == name.toLowerCase())) {
      return setState(() => _error = 'A category with this name already exists');
    }
    await app.saveCategory(
      widget.category?.copyWith(name: name, icon: _icon, color: _color) ??
          Category(id: AppState.newId(), name: name, icon: _icon, color: _color, position: app.categories.length),
    );
    if (mounted) Navigator.pop(context);
  }

  Future<void> _delete() async {
    final app = AppScope.read(context);
    final n = widget.expenseCount;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${widget.category!.name}?'),
        content: Text(
          n == 0 ? 'This category has no expenses.' : '$n ${n == 1 ? 'expense' : 'expenses'} will move to Other. No expenses are deleted.',
        ),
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
    if (ok != true) return;
    await app.deleteCategory(widget.category!.id);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final preview = Category(id: '_', name: _name.text, icon: _icon, color: _color);
    final editing = widget.category != null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(gutter, 16, gutter, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryBadge(preview, size: 44),
              const SizedBox(width: 14),
              Expanded(child: Text(editing ? 'Edit category' : 'New category', style: context.text.titleLarge)),
            ],
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            autofocus: !editing,
            textCapitalization: TextCapitalization.words,
            onChanged: (_) => setState(() => _error = null),
            decoration: InputDecoration(labelText: 'Name', errorText: _error),
          ),
          const SizedBox(height: 20),
          Text('Icon', style: context.text.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(key: k, value: icon) in categoryIcons.entries)
                Semantics(
                  label: '$k icon',
                  selected: k == _icon,
                  button: true,
                  excludeSemantics: true,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => setState(() => _icon = k),
                    child: Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: k == _icon ? p.field : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: k == _icon ? p.accentText : Colors.transparent, width: 1.5),
                      ),
                      child: Icon(icon, size: 20, color: k == _icon ? p.text : p.textMuted),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Colour', style: context.text.titleSmall),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final c in categoryPalette)
                Semantics(
                  label: 'Colour',
                  selected: c == _color,
                  button: true,
                  excludeSemantics: true,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = c),
                    child: Container(
                      width: 44,
                      height: 44,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: c == _color ? p.text : Colors.transparent, width: 1.5),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(color: Color(c), shape: BoxShape.circle),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 26),
          FilledButton(onPressed: _save, child: Text(editing ? 'Save' : 'Create category')),
          if (editing && widget.category!.id != Category.otherId) ...[
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                onPressed: _delete,
                style: TextButton.styleFrom(foregroundColor: p.danger),
                child: const Text('Delete category'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
