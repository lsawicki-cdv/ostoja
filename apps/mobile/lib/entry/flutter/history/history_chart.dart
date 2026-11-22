import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../../domain/entities/history.dart';

/// Draws a [HistoryChart]. Time is Unix seconds on the x axis, labelled in
/// local time. [format] writes a value with its unit for the touch tooltip.
class HistoryChartView extends StatelessWidget {
  const HistoryChartView({
    super.key,
    required this.chart,
    required this.range,
    required this.format,
  });

  final HistoryChart chart;
  final HistoryRange range;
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
    return LineChartData(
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
    // Bars sit at their index; the axis maps it back to the bucket start.
    return BarChartData(
      barGroups: [
        for (var i = 0; i < data.bars.length; i++)
          BarChartGroupData(
            x: i,
            barRods: [BarChartRodData(toY: data.bars[i].$2, color: color)],
          ),
      ],
      titlesData: _titles(
        label,
        (x) => data.bars[x.toInt()].$1.toDouble(),
        data.bars.length,
      ),
      barTouchData: BarTouchData(
        touchTooltipData: BarTouchTooltipData(
          getTooltipItem: (group, i, rod, _) => BarTooltipItem(
            '${_stamp(data.bars[group.x].$1)}\n${format(rod.toY)}',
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
