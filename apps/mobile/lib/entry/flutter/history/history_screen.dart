import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/history.dart';
import '../channel_texts.dart';
import '../channels/channel_list_controller.dart';
import '../error_banner.dart';
import '../ui/channel_screen.dart';
import '../ui/layout.dart';
import 'history_chart.dart';
import 'history_controller.dart';

/// History of one channel. It starts [history], which the caller owns and
/// disposes, and shares the list's [list] controller as `MeterScreen` does.
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({
    super.key,
    required this.history,
    required this.list,
    required this.channelId,
  });

  final HistoryController history;
  final ChannelListController list;
  final int channelId;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen>
    with ChannelScreenState<HistoryScreen> {
  @override
  ChannelListController get list => widget.list;

  @override
  int get channelId => widget.channelId;

  HistoryController get _h => widget.history;

  @override
  void initState() {
    super.initState();
    _h.start();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_h, list]),
      builder: (context, _) {
        final channel = this.channel;
        final banner = _h.banner ?? list.banner;
        return Scaffold(
          appBar: AppBar(title: Text(channel?.caption ?? 'History')),
          body: WideCap(
            child: Column(
              children: [
                if (banner != null) ErrorBanner(message: banner),
                Expanded(child: _body(channel)),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _body(Channel? channel) {
    final kind = _h.function.historyKind;
    final chart = _h.chart;
    final humidity =
        kind == HistoryKind.humidity ||
        (kind == HistoryKind.climate && _h.series == HistorySeries.humidity);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          children: [
            for (final r in HistoryRange.values)
              ChoiceChip(
                label: Text(historyRangeLabel(r)),
                selected: _h.range == r,
                onSelected: (_) => _h.range = r,
              ),
          ],
        ),
        if (kind == HistoryKind.climate)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SegmentedButton<HistorySeries>(
              segments: [
                for (final s in HistorySeries.values)
                  ButtonSegment(value: s, label: Text(historySeriesLabel(s))),
              ],
              selected: {_h.series},
              onSelectionChanged: (s) => _h.series = s.first,
            ),
          ),
        const SizedBox(height: 16),
        if (chart == null || (_h.loading && _isEmpty(chart)))
          const Center(child: CircularProgressIndicator())
        else if (_isEmpty(chart))
          const Center(child: Text(noHistory))
        else ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
              child: SizedBox(
                height: 240,
                child: HistoryChartView(
                  chart: chart,
                  range: _h.range,
                  now: _h.now,
                  format: (v) => _format(kind, humidity, channel, v),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            historySummary(
              chart,
              kind: kind!,
              humidity: humidity,
              unit: _unit(channel),
            ),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ],
      ],
    );
  }

  bool _isEmpty(HistoryChart chart) => switch (chart) {
    HistoryLine(:final points) => points.every((p) => p.$2 == null),
    HistoryBars(:final bars) => bars.isEmpty,
  };

  String? _unit(Channel? channel) => switch (channel?.state) {
    final ImpulseCounterState s => s.unit,
    _ => null,
  };

  String _format(
    HistoryKind? kind,
    bool humidity,
    Channel? channel,
    double v,
  ) => switch (kind) {
    HistoryKind.energy ||
    HistoryKind.counter => formatHistoryAmount(v, kind!, unit: _unit(channel)),
    _ => formatHistoryValue(v, humidity: humidity),
  };
}
