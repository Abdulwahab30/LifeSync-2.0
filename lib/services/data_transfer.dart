import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../data/models.dart';
import 'native.dart';

enum ExportFormat { csv, json }

/// Writes expenses to a file and opens the system share sheet.
/// JSON is the full-fidelity backup format and can be imported back.
Future<void> exportExpenses({
  required List<Expense> expenses,
  required List<Category> categories,
  required Currency currency,
  required ExportFormat format,
  required String label,
}) async {
  final name = 'lifesync-${label.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '-')}';
  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, '$name.${format.name}'));
  await file.writeAsString(switch (format) {
    ExportFormat.csv => _csv(expenses, categories, currency),
    ExportFormat.json => backupJson(expenses, categories, currency),
  });
  await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], subject: 'LifeSync – $label'));
}

String _csv(List<Expense> list, List<Category> cats, Currency c) {
  final names = {for (final x in cats) x.id: x.name};
  String cell(Object? v) {
    final s = '${v ?? ''}';
    return s.contains(RegExp(r'[",\n]')) ? '"${s.replaceAll('"', '""')}"' : s;
  }

  final rows = [
    ['Date', 'Time', 'Title', 'Category', 'Amount', 'Currency', 'Payment method', 'Recurring', 'Notes'],
    for (final e in list)
      [
        DateFormat('yyyy-MM-dd').format(e.occurredAt),
        e.hasTime ? DateFormat('HH:mm').format(e.occurredAt) : '',
        e.title,
        names[e.categoryId] ?? e.categoryId,
        (e.amount / 100).toStringAsFixed(2),
        c.code,
        e.paymentMethod?.label ?? '',
        e.recurring ? 'Yes' : 'No',
        e.notes ?? '',
      ],
  ];
  return rows.map((r) => r.map(cell).join(',')).join('\n');
}

String backupJson(List<Expense> expenses, List<Category> categories, Currency currency) => const JsonEncoder.withIndent('  ').convert({
  'app': 'LifeSync',
  'version': 1,
  'exportedAt': DateTime.now().toIso8601String(),
  'currency': currency.code,
  'categories': [for (final c in categories) c.toMap()],
  'expenses': [for (final e in expenses) e.toMap()],
});

typedef Backup = (List<Category>, List<Expense>);

/// Throws [FormatException] for files that aren't LifeSync backups.
Backup parseBackup(String text) {
  final data = jsonDecode(text);
  if (data is! Map || data['app'] != 'LifeSync' || data['expenses'] is! List) {
    throw const FormatException('This file is not a LifeSync backup.');
  }
  final cats = [for (final m in (data['categories'] as List? ?? const [])) Category.fromMap(Map.from(m))];
  final items = [for (final m in data['expenses'] as List) Expense.fromMap(Map.from(m))];
  return (cats, items);
}

/// Lets the user pick a LifeSync JSON backup anywhere the system picker
/// reaches (Downloads, Google Drive, ...). Returns null if cancelled.
Future<Backup?> pickBackup() async {
  final files = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['json']);
  if (files.isEmpty) return null;
  return parseBackup(await files.first.xFile.readAsString());
}

const _autoPrefix = 'lifesync-backup-';
const _keepAuto = 14;

/// Writes today's backup into the backup folder (one file per day, the
/// newest 14 kept). Older daily files are deleted.
Future<void> writeAutoBackup(String folder, String json) async {
  await Native.write(folder, '$_autoPrefix${DateFormat('yyyy-MM-dd').format(DateTime.now())}.json', json);
  final auto = (await listBackups(folder)).where((b) => b.name.startsWith(_autoPrefix)).toList();
  for (final old in auto.skip(_keepAuto)) {
    await Native.delete(old.uri);
  }
}

/// Every .json in the folder, newest first.
Future<List<({String name, String uri, DateTime modified})>> listBackups(String folder) async =>
    (await Native.list(folder))..sort((a, b) => b.modified.compareTo(a.modified));
