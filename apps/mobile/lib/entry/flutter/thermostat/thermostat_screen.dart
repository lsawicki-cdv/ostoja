import 'package:flutter/material.dart';

import '../../../domain/entities/action_kind.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../channels/channel_list_controller.dart';
import '../error_banner.dart';
import '../ui/channel_screen.dart';
import '../ui/temperature_dial.dart';
import '../ui/temperature_tint.dart';
import '../channel_texts.dart';

/// State line, on/off switch, schedule/manual selector and target dial for one
/// thermostat. It shares the list's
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
  static const TemperatureRange _defaultRange = (min: 5.0, max: 30.0);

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
    final target =
        _chosen ?? (current == null ? null : snapTemperature(current, range));
    final isOn = state is ThermostatState && state.isOn == true;
    final canSet = channel.online && isOn;
    final canStep = canSet && target != null;
    final scheduleRunning = state is ThermostatState
        ? state.scheduleRunning
        : null;
    final canSwitchMode = canSet && scheduleRunning != null;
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
          if (state is ThermostatState)
            Text(
              key: const Key('thermostat-state'),
              thermostatStateLine(channel.function, state),
              style: Theme.of(context).textTheme.titleMedium,
            ),
          if (channel.offers(ActionKind.turnOn) &&
              channel.offers(ActionKind.turnOff))
            Align(
              alignment: Alignment.centerRight,
              child: Semantics(
                label: channel.caption,
                child: Switch(
                  key: const Key('thermostat-switch'),
                  value: isOn,
                  onChanged: channel.online
                      ? (v) => list.act(
                          channel,
                          v ? const TurnOn() : const TurnOff(),
                        )
                      : null,
                ),
              ),
            ),
          if (channel.offers(ActionKind.switchToProgram) &&
              channel.offers(ActionKind.switchToManual))
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: SegmentedButton<bool>(
                key: const Key('thermostat-mode'),
                emptySelectionAllowed: true,
                segments: const [
                  ButtonSegment(value: true, label: Text('Schedule')),
                  ButtonSegment(value: false, label: Text('Manual')),
                ],
                selected: {?scheduleRunning},
                onSelectionChanged: canSwitchMode
                    ? (v) {
                        if (v.isEmpty) return;
                        list.act(
                          channel,
                          v.single
                              ? const SwitchToProgram()
                              : const SwitchToManual(),
                        );
                      }
                    : null,
              ),
            ),
          Card(
            key: const Key('thermostat-card'),
            color: cardSurface(
              scheme,
              online: channel.online,
              celsius: state is ThermostatState ? state.temperature : null,
            ),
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
                          enabled: canSet,
                          onChanged: (t) => setState(() => _chosen = t),
                        ),
                      ),
                    ),
                  ),
                  if (!channel.online) const Text('offline'),
                  Opacity(
                    opacity: canSet ? 1 : 0.5,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          key: const Key('target-down'),
                          icon: const Icon(Icons.remove),
                          tooltip: 'Lower target',
                          onPressed: canStep && target > range.min
                              ? () => stepBy(-temperatureStep)
                              : null,
                        ),
                        IconButton(
                          key: const Key('target-up'),
                          icon: const Icon(Icons.add),
                          tooltip: 'Raise target',
                          onPressed: canStep && target < range.max
                              ? () => stepBy(temperatureStep)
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
}
