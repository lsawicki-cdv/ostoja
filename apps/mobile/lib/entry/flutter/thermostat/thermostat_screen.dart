import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../channels/channel_list_controller.dart';
import '../pending_tracker.dart';

/// Target temperature stepper for one thermostat. It shares the list's
/// [controller] (poll, pending tracker, action handling), which the caller owns.
class ThermostatScreen extends StatefulWidget {
  const ThermostatScreen({
    super.key,
    required this.controller,
    required this.channelId,
  });

  final ChannelListController controller;
  final int channelId;

  @override
  State<ThermostatScreen> createState() => _ThermostatScreenState();
}

class _ThermostatScreenState extends State<ThermostatScreen> {
  static const _step = 0.5;
  static const _defaultRange = (min: 5.0, max: 30.0);

  ChannelListController get _c => widget.controller;
  double? _chosen;
  double? _seenTarget;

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
      listenable: Listenable.merge([_c, _c.tracker]),
      builder: (context, _) {
        final channel = _channel();
        return Scaffold(
          appBar: AppBar(title: Text(channel?.caption ?? 'Thermostat')),
          body: channel == null
              ? const Center(child: CircularProgressIndicator())
              : _content(channel),
        );
      },
    );
  }

  Widget _content(Channel channel) {
    final range = channel.temperatureRange ?? _defaultRange;
    final current = channel.state.targetTemperature;
    // A new target from the device or a schedule replaces the user's choice.
    if (current != _seenTarget) {
      _seenTarget = current;
      _chosen = null;
    }
    final target = _chosen ?? (current == null ? null : _snap(current, range));
    final canStep = channel.online && target != null;
    final pending = _c.tracker.statusOf(channel.id);
    final error = _c.actionError(channel.id);

    void stepBy(double delta) =>
        setState(() => _chosen = (target! + delta).clamp(range.min, range.max));

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Current ${_temp(channel.state.temperature)}'),
          if (!channel.online) const Text('offline'),
          const SizedBox(height: 16),
          Opacity(
            opacity: channel.online ? 1 : 0.5,
            child: Row(
              children: [
                IconButton(
                  key: const Key('target-down'),
                  icon: const Icon(Icons.remove),
                  onPressed: canStep && target > range.min
                      ? () => stepBy(-_step)
                      : null,
                ),
                Text(
                  target == null ? 'no target set' : 'Target ${_temp(target)}',
                ),
                IconButton(
                  key: const Key('target-up'),
                  icon: const Icon(Icons.add),
                  onPressed: canStep && target < range.max
                      ? () => stepBy(_step)
                      : null,
                ),
              ],
            ),
          ),
          FilledButton(
            key: const Key('target-confirm'),
            onPressed: canStep && target != current
                ? () => _c.act(channel, SetTemperature(target))
                : null,
            child: const Text('Confirm'),
          ),
          if (pending == PendingStatus.pending) const Text('pending'),
          if (pending == PendingStatus.notConfirmed)
            const Text('Not confirmed by the device'),
          if (error != null)
            Text(
              error,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    );
  }

  double _snap(double t, ({double min, double max}) range) =>
      ((t / _step).round() * _step).clamp(range.min, range.max);

  String _temp(double? v) =>
      v == null ? 'unknown' : '${v.toStringAsFixed(1)} °C';
}
