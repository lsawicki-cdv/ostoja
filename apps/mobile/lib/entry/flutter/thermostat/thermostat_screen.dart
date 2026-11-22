import 'package:flutter/material.dart';

import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../channels/channel_list_controller.dart';
import '../error_banner.dart';
import '../ui/channel_screen.dart';
import '../ui/temperature_dial.dart';
import '../ui/temperature_tint.dart';
import '../channel_texts.dart';

/// Target temperature dial and stepper for one thermostat. It shares the list's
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

class _ThermostatScreenState extends State<ThermostatScreen>
    with ChannelScreenState<ThermostatScreen> {
  static const _step = 0.5;
  static const _defaultRange = (min: 5.0, max: 30.0);

  @override
  ChannelListController get list => widget.controller;

  @override
  int get channelId => widget.channelId;
  double? _chosen;
  double? _seenTarget;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([list, list.tracker]),
      builder: (context, _) {
        final channel = this.channel;
        final banner = list.banner;
        return Scaffold(
          appBar: AppBar(title: Text(channel?.caption ?? 'Thermostat')),
          body: Column(
            children: [
              if (banner != null) ErrorBanner(message: banner),
              Expanded(
                child: channel == null
                    ? LoadingUnlessBanner(hasBanner: banner != null)
                    : _content(channel),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _content(Channel channel) {
    final range = channel.temperatureRange ?? _defaultRange;
    final state = channel.state;
    final current = state is ThermostatState ? state.targetTemperature : null;
    // A new target from the device or a schedule replaces the user's choice.
    if (current != _seenTarget) {
      _seenTarget = current;
      _chosen = null;
    }
    final target = _chosen ?? (current == null ? null : _snap(current, range));
    final canStep = channel.online && target != null;
    final pendingLabel = pendingText(list.tracker.statusOf(channel.id));
    final error = list.actionError(channel.id);

    void stepBy(double delta) =>
        setState(() => _chosen = (target! + delta).clamp(range.min, range.max));

    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Card(
            key: const Key('thermostat-card'),
            color: channel.online
                ? tintedSurface(
                    scheme,
                    state is ThermostatState ? state.temperature : null,
                  )
                : scheme.surfaceContainerLowest,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 320),
                      child: AspectRatio(
                        aspectRatio: 1,
                        child: TemperatureDial(
                          target: target,
                          range: range,
                          current: state is ThermostatState
                              ? state.temperature
                              : null,
                          enabled: channel.online,
                          onChanged: (t) => setState(() => _chosen = t),
                        ),
                      ),
                    ),
                  ),
                  if (!channel.online) const Text('offline'),
                  Opacity(
                    opacity: channel.online ? 1 : 0.5,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          key: const Key('target-down'),
                          icon: const Icon(Icons.remove),
                          tooltip: 'Lower target',
                          onPressed: canStep && target > range.min
                              ? () => stepBy(-_step)
                              : null,
                        ),
                        IconButton(
                          key: const Key('target-up'),
                          icon: const Icon(Icons.add),
                          tooltip: 'Raise target',
                          onPressed: canStep && target < range.max
                              ? () => stepBy(_step)
                              : null,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('target-confirm'),
            onPressed: canStep && target != current
                ? () => list.act(channel, SetTemperature(target))
                : null,
            child: const Text('Confirm'),
          ),
          if (pendingLabel != null) Text(pendingLabel),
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
}
