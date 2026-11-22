import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../domain/entities/history.dart';

/// Starts, in Unix seconds, of every local hour (24 h) or day (7 d, 30 d) from
/// the one containing `now - range` to the one containing [now]: the buckets
/// `BuildHistoryChart` fills, including the partial first one.
List<int> historyBarSlots(HistoryRange range, DateTime now) {
  final from = now.subtract(range.length);
  int secs(DateTime t) => t.millisecondsSinceEpoch ~/ 1000;
  if (range == HistoryRange.day) {
    final first = DateTime(from.year, from.month, from.day, from.hour);
    final last = secs(DateTime(now.year, now.month, now.day, now.hour));
    return [
      for (var t = first; secs(t) <= last; t = t.add(const Duration(hours: 1)))
        secs(t),
    ];
  }
  final last = secs(DateTime(now.year, now.month, now.day));
  return [
    for (
      var t = DateTime(from.year, from.month, from.day);
      secs(t) <= last;
      t = DateTime(t.year, t.month, t.day + 1)
    )
      secs(t),
  ];
}

/// Draws a [HistoryChart]. Time is Unix seconds on the x axis, labelled in
/// local time; the axis spans the range ending at [now]. [format] writes a value with its unit for the touch tooltip.
class HistoryChartView extends StatelessWidget {
  const HistoryChartView({
    super.key,
    required this.chart,
    required this.range,
    required this.now,
    required this.format,
  });

  final HistoryChart chart;
  final HistoryRange range;

  /// The right edge of the x axis; the chart never reads the clock itself.
  final DateTime now;
  final String Function(double value) format;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.primary;
    final style = TextStyle(
      color: Theme.of(context).colorScheme.onInverseSurface,
    );
    final label = Theme.of(context).textTheme.bodySmall;
    return switch (chart) {
      HistoryLine() => LineChart(
        _line(chart as HistoryLine, color, style, label),
      ),
      HistoryBars() => BarChart(
        _bars(chart as HistoryBars, color, style, label),
      ),
    };
  }

  LineChartData _line(
    HistoryLine line,
    Color color,
    TextStyle style,
    TextStyle? label,
  ) {
    final spots = [
      for (final (at, value) in line.points)
        value == null ? FlSpot.nullSpot : FlSpot(at.toDouble(), value),
    ];
    final end = now.millisecondsSinceEpoch / 1000;
    return LineChartData(
      minX: end - range.length.inSeconds,
      maxX: end,
      lineBarsData: [
        LineChartBarData(
          spots: spots,
          color: color,
          dotData: FlDotData(show: line.points.length < 2),
          barWidth: 2,
        ),
      ],
      titlesData: _titles(label, (x) => x),
      lineTouchData: LineTouchData(
        touchTooltipData: LineTouchTooltipData(
          getTooltipItems: (touched) => [
            for (final s in touched)
              LineTooltipItem('${_stamp(s.x.toInt())}\n${format(s.y)}', style),
          ],
        ),
      ),
    );
  }

  BarChartData _bars(
    HistoryBars data,
    Color color,
    TextStyle style,
    TextStyle? label,
  ) {
    // Bars sit at the index of their slot; the axis maps it back to its start.
    final slots = historyBarSlots(range, now);
    final byIndex = {
      for (final (at, value) in data.bars)
        if (slots.contains(at)) slots.indexOf(at): value,
    };
    return BarChartData(
      barGroups: [
        for (var i = 0; i < slots.length; i++)
          BarChartGroupData(
            x: i,
            barRods: [
              if (byIndex.containsKey(i))
                BarChartRodData(toY: byIndex[i]!, color: color),
            ],
          ),
      ],
      titlesData: _titles(
        label,
        (x) => slots[x.toInt()].toDouble(),
        slots.length,
      ),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipItem: (group, i, rod, _) => BarTooltipItem(
            '${_stamp(slots[group.x])}\n${format(rod.toY)}',
            style,
          ),
        ),
      ),
    );
  }

  FlTitlesData _titles(
    TextStyle? label,
    double Function(double x) seconds, [
    int? barCount,
  ]) {
    final interval = barCount == null
        ? range.length.inSeconds / 4
        : (barCount / 4).ceilToDouble().clamp(1, double.infinity);
    return FlTitlesData(
      topTitles: const AxisTitles(),
      rightTitles: const AxisTitles(),
      bottomTitles: AxisTitles(
        sideTitles: SideTitles(
          showTitles: true,
          interval: interval.toDouble(),
          reservedSize: 28,
          getTitlesWidget: (x, meta) {
            if (barCount != null && (x != x.roundToDouble() || x >= barCount)) {
              return const SizedBox.shrink();
            }
            return SideTitleWidget(
              meta: meta,
              child: Text(_label(seconds(x).toInt()), style: label),
            );
          },
        ),
      ),
    );
  }

  String _label(int at) {
    final d = DateTime.fromMillisecondsSinceEpoch(at * 1000);
    return range == HistoryRange.day ? _hm(d) : '${d.day}.${pad2(d.month)}';
  }

  String _stamp(int at) {
    final d = DateTime.fromMillisecondsSinceEpoch(at * 1000);
    return '${d.day}.${pad2(d.month)} ${_hm(d)}';
  }

  String _hm(DateTime d) => '${pad2(d.hour)}:${pad2(d.minute)}';

  String pad2(int n) => n.toString().padLeft(2, '0');
}
