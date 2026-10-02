import 'package:intl/intl.dart';

import '../data/models.dart';
import '../domain/analytics.dart';

/// App-wide formatter. The currency is set by [AppState] whenever settings change.
final fmt = Formatter();

class Formatter {
  Currency currency = currencies.first;

  static final _whole = NumberFormat('#,##0', 'en_US');
  static final _fraction = NumberFormat('#,##0.00', 'en_US');
  static final _compact = NumberFormat.compact(locale: 'en_US');

  String get _prefix => currency.symbol.length > 1 ? '${currency.symbol} ' : currency.symbol;

  /// "Rs. 42,850", decimals only when the amount has a fractional part.
  String money(num minor, {bool negative = false}) {
    final v = minor / 100;
    final body = (minor % 100 == 0 ? _whole : _fraction).format(v.abs());
    return '${negative ? '−' : ''}$_prefix$body';
  }

  /// "Rs. 1.2K" for tight spaces such as chart axes and calendar cells.
  String compact(num minor) => '$_prefix${_compact.format(minor / 100)}';

  /// Bare compact number without currency, e.g. "1.2K".
  String compactBare(num minor) => _compact.format(minor / 100);

  /// Parses user input like "1,250.50" into minor units.
  static int? parseAmount(String text) {
    final v = double.tryParse(text.replaceAll(',', '').trim());
    if (v == null || v <= 0) return null;
    return (v * 100).round();
  }

  static String inputAmount(int minor) =>
      minor % 100 == 0 ? '${minor ~/ 100}' : (minor / 100).toStringAsFixed(2);

  String pct(double? p) => p == null ? '–' : '${p > 0 ? '+' : p < 0 ? '−' : ''}${p.abs().toStringAsFixed(p.abs() < 10 ? 1 : 0)}%';

  String month(DateTime m) => DateFormat('MMMM y').format(m);
  String monthShort(DateTime m) => DateFormat('MMM').format(m);
  String monthName(DateTime m) => DateFormat('MMMM').format(m);
  String time(DateTime t) => DateFormat('h:mm a').format(t);
  String dayShort(DateTime d) => DateFormat('EEE d').format(d);
  String weekday(DateTime d) => DateFormat('EEEE').format(d);
  String dayLong(DateTime d) => DateFormat('EEEE, d MMMM').format(d);
  String date(DateTime d) => DateFormat('d MMM y').format(d);

  /// "Today", "Yesterday", or "Mon, 29 September".
  String relativeDay(DateTime d, {DateTime? now}) {
    final diff = daysBetween(d, now ?? DateTime.now());
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return DateFormat(d.year == (now ?? DateTime.now()).year ? 'EEE, d MMMM' : 'EEE, d MMM y').format(d);
  }

  String period(Period p) {
    final last = addDays(p.end, -1);
    if (p == Period.month(p.start)) return month(p.start);
    if (p.start.year == last.year) {
      return '${DateFormat('d MMM').format(p.start)} – ${DateFormat('d MMM y').format(last)}';
    }
    return '${date(p.start)} – ${date(last)}';
  }
}
