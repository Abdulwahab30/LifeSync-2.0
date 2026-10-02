import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../core/format.dart';
import '../core/theme.dart';
import '../data/models.dart';
import '../domain/analytics.dart';
import 'widgets.dart';

/// Rounds a chart ceiling up to a readable step (1, 2, 2.5, 5 × 10ⁿ) per gridline.
double niceMax(double v, {int lines = 3}) {
  if (v <= 0) return 1;
  final raw = v / lines;
  final mag = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  final step = [1, 2, 2.5, 5, 10].map((s) => s * mag).firstWhere((s) => s >= raw);
  return step * lines;
}

Duration _anim(BuildContext c) => MediaQuery.disableAnimationsOf(c) ? Duration.zero : const Duration(milliseconds: 380);

Color _tipBg(Palette p) => p.dark ? const Color(0xFF2B2F27) : const Color(0xFF1E211B);
const _tipTitle = TextStyle(fontFamily: 'Inter', fontSize: 12, color: Color(0xFFB9BDB1), fontWeight: FontWeight.w500);
const _tipValue = TextStyle(
    fontFamily: 'Inter', fontSize: 14, color: Color(0xFFF4F5EF), fontWeight: FontWeight.w600, fontFeatures: [FontFeature.tabularFigures()]);

FlTitlesData _titles(BuildContext context, {required List<String> bottom, required double interval, bool right = true}) {
  final style = context.text.labelSmall!;
  return FlTitlesData(
    topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    leftTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
    rightTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: right,
        reservedSize: 44,
        interval: interval,
        getTitlesWidget: (v, meta) => v == 0 || v > meta.max
            ? const SizedBox.shrink()
            : SideTitleWidget(meta: meta, space: 8, child: Text(fmt.compactBare(v * 100), style: style)),
      ),
    ),
    bottomTitles: AxisTitles(
      sideTitles: SideTitles(
        showTitles: true,
        reservedSize: 26,
        interval: 1,
        getTitlesWidget: (v, meta) {
          final i = v.round();
          if (i != v || i < 0 || i >= bottom.length || bottom[i].isEmpty) return const SizedBox.shrink();
          return SideTitleWidget(meta: meta, space: 8, child: Text(bottom[i], style: style));
        },
      ),
    ),
  );
}

FlGridData _grid(Palette p, double interval) => FlGridData(
      drawVerticalLine: false,
      horizontalInterval: interval,
      getDrawingHorizontalLine: (_) => FlLine(color: p.hairline, strokeWidth: 1, dashArray: const [3, 4]),
    );

/// Single-series bar chart. Values are minor units; tap a bar for its exact amount.
class Bars extends StatelessWidget {
  const Bars({
    super.key,
    required this.values,
    required this.axisLabels,
    required this.tipTitles,
    this.highlight,
    this.futureFrom,
    this.height = 180,
    this.axis = true,
  });

  /// Show the value axis; off for compact sparklines.
  final bool axis;

  final List<int> values;
  final List<String> axisLabels;
  final List<String> tipTitles;

  /// Bar drawn in full accent; others are softened when set.
  final int? highlight;

  /// Bars from this index on are days that haven't happened yet.
  final int? futureFrom;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxY = niceMax(values.fold(0, math.max) / 100);
    final interval = maxY / 3;
    final width = (MediaQuery.sizeOf(context).width - 2 * gutter - (axis ? 52 : 40)) / values.length;
    final barW = (width * 0.62).clamp(3.0, 22.0);
    return Semantics(
      label: 'Bar chart. ${[for (var i = 0; i < values.length; i++) if (values[i] > 0) '${tipTitles[i]}: ${fmt.money(values[i])}'].join('; ')}',
      child: SizedBox(
        height: height,
        child: BarChart(
          duration: _anim(context),
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceBetween,
            gridData: axis ? _grid(p, interval) : const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            titlesData: _titles(context, bottom: axisLabels, interval: interval, right: axis),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => _tipBg(p),
                tooltipBorderRadius: BorderRadius.circular(10),
                tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItem: (g, _, _, _) => BarTooltipItem(
                  '${tipTitles[g.x]}\n',
                  _tipTitle,
                  children: [TextSpan(text: fmt.money(values[g.x]), style: _tipValue)],
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < values.length; i++)
                BarChartGroupData(x: i, barRods: [
                  BarChartRodData(
                    toY: values[i] / 100,
                    width: barW,
                    color: futureFrom != null && i >= futureFrom!
                        ? p.chartMuted
                        : highlight != null && i != highlight
                            ? p.chart.withValues(alpha: 0.55)
                            : p.chart,
                    borderRadius: BorderRadius.vertical(top: Radius.circular(math.min(4, barW / 2))),
                  ),
                ]),
            ],
          ),
        ),
      ),
    );
  }
}

class LineSeries {
  const LineSeries(this.name, this.values, this.color);
  final String name;
  final List<int> values;
  final Color color;
}

/// One or more lines over the same x axis. A single series gets a soft fill.
class Lines extends StatelessWidget {
  const Lines({super.key, required this.series, required this.axisLabels, required this.tipTitles, this.height = 190});
  final List<LineSeries> series;
  final List<String> axisLabels;
  final List<String> tipTitles;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final maxY = niceMax(series.expand((s) => s.values).fold(0, math.max) / 100);
    final interval = maxY / 3;
    final single = series.length == 1;
    final n = series.first.values.length;
    return Semantics(
      label: 'Line chart of ${series.map((s) => s.name).join(', ')} over ${tipTitles.first} to ${tipTitles.last}.',
      child: SizedBox(
        height: height,
        child: LineChart(
          duration: _anim(context),
          LineChartData(
            minY: 0,
            maxY: maxY,
            minX: 0,
            maxX: math.max(1, n - 1).toDouble(),
            gridData: _grid(p, interval),
            borderData: FlBorderData(show: false),
            titlesData: _titles(context, bottom: axisLabels, interval: interval),
            lineTouchData: LineTouchData(
              getTouchedSpotIndicator: (bar, idx) => [
                for (final _ in idx)
                  TouchedSpotIndicatorData(
                    FlLine(color: p.textFaint.withValues(alpha: 0.5), strokeWidth: 1),
                    FlDotData(
                      getDotPainter: (_, _, b, _) => FlDotCirclePainter(radius: 4, color: b.color ?? p.chart, strokeWidth: 2, strokeColor: p.bg),
                    ),
                  ),
              ],
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => _tipBg(p),
                tooltipBorderRadius: BorderRadius.circular(10),
                tooltipPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                fitInsideHorizontally: true,
                fitInsideVertically: true,
                getTooltipItems: (spots) => [
                  for (final (i, s) in spots.indexed)
                    LineTooltipItem(
                      i == 0 ? '${tipTitles[s.x.round()]}\n' : '',
                      _tipTitle,
                      textAlign: TextAlign.left,
                      children: [
                        TextSpan(
                          text: single
                              ? fmt.money(series[s.barIndex].values[s.x.round()])
                              : '${series[s.barIndex].name}  ${fmt.money(series[s.barIndex].values[s.x.round()])}',
                          style: _tipValue.copyWith(fontSize: single ? 14 : 13),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            lineBarsData: [
              for (final s in series)
                LineChartBarData(
                  spots: [for (var i = 0; i < s.values.length; i++) FlSpot(i.toDouble(), s.values[i] / 100)],
                  isCurved: true,
                  curveSmoothness: 0.22,
                  preventCurveOverShooting: true,
                  color: s.color,
                  barWidth: single ? 2.4 : 2,
                  isStrokeCapRound: true,
                  dotData: FlDotData(show: n <= 12, getDotPainter: (_, _, _, _) => FlDotCirclePainter(radius: 2.5, color: s.color, strokeWidth: 0)),
                  belowBarData: BarAreaData(
                    show: single,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [s.color.withValues(alpha: p.dark ? 0.22 : 0.18), s.color.withValues(alpha: 0)],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Donut of category shares with a tappable legend. The centre shows the
/// total, or the touched category's amount.
class CategoryBreakdown extends StatefulWidget {
  const CategoryBreakdown({super.key, required this.totals, required this.categoryOf, this.maxRows = 6});
  final List<CategoryTotal> totals;
  final Category Function(String id) categoryOf;
  final int maxRows;

  @override
  State<CategoryBreakdown> createState() => _CategoryBreakdownState();
}

class _CategoryBreakdownState extends State<CategoryBreakdown> {
  int? _touched;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final totals = widget.totals;
    final sum = totals.fold<int>(0, (s, c) => s + c.total);
    final touched = _touched != null && _touched! < totals.length ? totals[_touched!] : null;
    final rows = _expanded ? totals : totals.take(widget.maxRows).toList();
    return Column(children: [
      SizedBox(
        height: 200,
        child: Stack(alignment: Alignment.center, children: [
          PieChart(
            duration: _anim(context),
            PieChartData(
              startDegreeOffset: -90,
              sectionsSpace: 2.5,
              centerSpaceRadius: 70,
              pieTouchData: PieTouchData(
                touchCallback: (event, r) {
                  if (!event.isInterestedForInteractions) return;
                  final i = r?.touchedSection?.touchedSectionIndex;
                  setState(() => _touched = i == null || i < 0 ? null : i);
                },
              ),
              sections: [
                for (final (i, c) in totals.indexed)
                  PieChartSectionData(
                    value: c.total.toDouble(),
                    color: Color(widget.categoryOf(c.categoryId).color)
                        .withValues(alpha: _touched == null || _touched == i ? 1 : 0.35),
                    radius: _touched == i ? 24 : 18,
                    showTitle: false,
                  ),
              ],
            ),
          ),
          IgnorePointer(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(touched == null ? 'Total' : widget.categoryOf(touched.categoryId).name, style: context.text.labelMedium),
              const SizedBox(height: 2),
              Text(fmt.money(touched?.total ?? sum), style: context.text.titleLarge),
              if (touched != null) Text('${(touched.share * 100).toStringAsFixed(1)}%', style: context.text.labelSmall),
            ]),
          ),
        ]),
      ),
      const SizedBox(height: 18),
      for (final (i, c) in rows.indexed)
        InkWell(
          onTap: () => setState(() => _touched = _touched == i ? null : i),
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 9),
            child: Column(children: [
              Row(children: [
                CategoryDot(Color(widget.categoryOf(c.categoryId).color)),
                const SizedBox(width: 10),
                Expanded(child: Text(widget.categoryOf(c.categoryId).name, style: context.text.bodyMedium)),
                Text('${(c.share * 100).round()}%', style: context.text.labelMedium),
                SizedBox(
                  width: 104,
                  child: Text(fmt.money(c.total), style: context.text.bodyMedium!.copyWith(fontWeight: FontWeight.w500), textAlign: TextAlign.right),
                ),
              ]),
              const SizedBox(height: 7),
              Padding(
                padding: const EdgeInsets.only(left: 18),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: c.share,
                    minHeight: 3,
                    backgroundColor: p.hairline,
                    color: Color(widget.categoryOf(c.categoryId).color).withValues(alpha: _touched == null || _touched == i ? 0.9 : 0.35),
                  ),
                ),
              ),
            ]),
          ),
        ),
      if (totals.length > widget.maxRows)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => setState(() => _expanded = !_expanded),
            child: Text(_expanded ? 'Show fewer' : 'Show all ${totals.length} categories'),
          ),
        ),
    ]);
  }
}

/// Axis labels for a run of days: weekday initials for a week, sparse dates otherwise.
List<String> dayAxisLabels(List<DateTime> days) {
  if (days.length <= 7) return [for (final d in days) fmt.dayShort(d).substring(0, 3)];
  final step = days.length <= 31 ? 7 : (days.length / 5).ceil();
  return [
    for (final (i, d) in days.indexed)
      i % step == 0 ? (days.length <= 31 ? '${d.day}' : '${d.day} ${fmt.monthShort(d)}') : '',
  ];
}
