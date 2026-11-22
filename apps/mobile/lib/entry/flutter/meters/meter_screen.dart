import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_state.dart';
import '../channel_texts.dart';
import '../channels/channel_list_controller.dart';
import '../error_banner.dart';

/// Per-phase values of an electricity meter, or the details of an impulse
/// counter. It shares the list's [controller], which the caller owns.
class MeterScreen extends StatefulWidget {
  const MeterScreen({
    super.key,
    required this.controller,
    required this.channelId,
    this.onOpenHistory,
  });

  final ChannelListController controller;
  final int channelId;

  /// Shows a History button when set.
  final VoidCallback? onOpenHistory;

  @override
  State<MeterScreen> createState() => _MeterScreenState();
}

class _MeterScreenState extends State<MeterScreen> {
  ChannelListController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    // The list route is covered by now; keep states fresh while this is shown.
    // The list's didPopNext resumes polling when this screen is popped.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _c.poll.onTopRoute();
    });
  }

  Channel? _channel() {
    for (final c in _c.channels ?? const <Channel>[]) {
      if (c.id == widget.channelId) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final channel = _channel();
        final banner = _c.banner;
        return Scaffold(
          appBar: AppBar(title: Text(channel?.caption ?? 'Meter')),
          body: Column(
            children: [
              if (banner != null) ErrorBanner(message: banner),
              Expanded(
                child: channel == null
                    ? LoadingUnlessBanner(hasBanner: banner != null)
                    : ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          if (!channel.online) const Text('offline'),
                          ..._lines(channel.state),
                          if (widget.onOpenHistory != null)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton(
                                onPressed: widget.onOpenHistory,
                                child: const Text('History'),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _lines(ChannelState state) => switch (state) {
    ElectricityMeterState(:final phases) => [
      for (final p in phases) ...[
        Text(
          'Phase ${p.number}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        Text('Voltage ${formatMeasure(p.voltage, 'V', 1)}'),
        Text('Current ${formatMeasure(p.current, 'A', 3)}'),
        Text('Power ${formatMeasure(p.powerActive, 'W', 0)}'),
        Text('Energy ${formatMeasure(p.totalForwardActiveEnergy, 'kWh', 2)}'),
        const SizedBox(height: 12),
      ],
      ..._price(state.pricePerUnit, state.totalCost, state.currency),
    ],
    final ImpulseCounterState s => [
      Text('Value ${formatImpulseCounter(s)}'),
      Text('Counter ${s.counter ?? noValue}'),
      ..._price(s.pricePerUnit, s.totalCost, s.currency),
    ],
    _ => const [],
  };

  List<Widget> _price(double? price, double? cost, String? currency) {
    // No currency means no price is set; the cloud then sends 0 for both.
    if (price == null || currency == null) return const [];
    return [
      Text('Price per unit ${price.toStringAsFixed(4)} $currency'),
      Text(
        'Total cost ${cost == null ? noValue : cost.toStringAsFixed(2)} '
        '$currency',
      ),
    ];
  }
}
