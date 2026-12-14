import 'package:flutter/material.dart';

import '../../../domain/entities/action_kind.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/channel_function.dart';
import '../channels/channel_list_controller.dart';
import '../error_banner.dart';
import '../ui/channel_screen.dart';
import '../ui/confirm_action.dart';
import '../ui/layout.dart';
import '../ui/temperature_dial.dart';
import '../ui/temperature_tint.dart';
import '../channel_texts.dart';
import 'schedule_screen.dart';

/// State line, on/off switch, schedule/manual selector, target controls and
/// schedule button for one thermostat. It shares the list's [controller] (poll,
/// pending tracker, action handling), which the caller owns.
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
  double? _chosenCool;
  double? _seenCool;

  Future<void> _send(Channel channel, ChannelAction action) async {
    if (await confirmAction(context, channel, action) && mounted) {
      list.act(channel, action);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([list, list.tracker]),
      builder: (context, _) {
        final channel = this.channel;
        final banner = list.banner;
        return Scaffold(
          appBar: AppBar(title: Text(channel?.caption ?? 'Thermostat')),
          body: WideCap(
            child: Column(
              children: [
                if (banner != null) ErrorBanner(message: banner),
                Expanded(
                  child: channel == null
                      ? LoadingUnlessBanner(hasBanner: banner != null)
                      : _content(channel),
                ),
              ],
            ),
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
    final heatCool = channel.function == ChannelFunction.thermostatHeatCool;
    final reportedCool = state is ThermostatState ? state.targetCool : null;
    if (reportedCool != _seenCool) {
      _seenCool = reportedCool;
      _chosenCool = null;
    }
    final cool =
        _chosenCool ??
        (reportedCool == null ? null : snapTemperature(reportedCool, range));
    final mode = state is ThermostatState ? state.mode : null;
    final showHeat = mode != ThermostatMode.cool;
    final showCool = mode != ThermostatMode.heat;
    final offset = channel.heatCoolOffset ?? 0;
    final gapBroken =
        heatCool &&
        showHeat &&
        showCool &&
        target != null &&
        cool != null &&
        target > cool - offset;
    final heatChanged = showHeat && target != current;
    final coolChanged = showCool && cool != reportedCool;
    final isOn = state is ThermostatState && state.isOn == true;
    final canSet = channel.online && isOn;
    final canStep = canSet && target != null;
    final scheduleRunning = state is ThermostatState
        ? state.scheduleRunning
        : null;
    final canSwitchMode = canSet && scheduleRunning != null;
    final pendingLabel = pendingText(list.tracker.statusOf(channel.id));
    final error = list.actionError(channel.id);

    void stepBy(double delta) => setState(
      () => _chosen = stepTemperature(target!, delta, range.min, range.max),
    );

    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (state is ThermostatState)
            Text(
              key: const Key('thermostat-state'),
              thermostatStateLine(
                channel.function,
                state,
                online: channel.online,
              ),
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
                      ? (v) =>
                            _send(channel, v ? const TurnOn() : const TurnOff())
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
                        _send(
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
                  if (heatCool) ...[
                    if (showHeat)
                      _TargetRow(
                        label: 'Heat',
                        keyPrefix: 'heat',
                        value: target,
                        range: range,
                        enabled: canSet,
                        onChanged: (v) => setState(() => _chosen = v),
                      ),
                    if (showCool)
                      _TargetRow(
                        label: 'Cool',
                        keyPrefix: 'cool',
                        value: cool,
                        range: range,
                        enabled: canSet,
                        onChanged: (v) => setState(() => _chosenCool = v),
                      ),
                  ] else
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
                  if (!heatCool)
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
          if (gapBroken)
            Text(
              'Heat must be at least ${formatTemperature(offset)} below cool',
              style: TextStyle(color: scheme.error),
            ),
          if (heatCool)
            FilledButton(
              key: const Key('targets-confirm'),
              onPressed: canSet && !gapBroken && (heatChanged || coolChanged)
                  ? () => _send(
                      channel,
                      SetTemperatures(
                        heat: heatChanged ? target : null,
                        cool: coolChanged ? cool : null,
                      ),
                    )
                  : null,
              child: const Text('Confirm'),
            )
          else
            FilledButton(
              key: const Key('target-confirm'),
              onPressed: canStep && target != current
                  ? () => _send(channel, SetTemperature(target))
                  : null,
              child: const Text('Confirm'),
            ),
          if (channel.schedule != null)
            TextButton(
              key: const Key('thermostat-schedule'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ScheduleScreen(controller: list, channelId: channel.id),
                ),
              ),
              child: const Text('Schedule'),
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

/// One 422 target: label, value ("no target set" when null) and a stepper.
class _TargetRow extends StatelessWidget {
  const _TargetRow({
    required this.label,
    required this.keyPrefix,
    required this.value,
    required this.range,
    required this.enabled,
    required this.onChanged,
  });

  final String label;
  final String keyPrefix;
  final double? value;
  final TemperatureRange range;
  final bool enabled;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    final v = value;
    final canStep = enabled && v != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Row(
        children: [
          Expanded(
            child: Text(
              v == null
                  ? '$label: no target set'
                  : '$label ${formatTemperature(v)}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          IconButton(
            key: Key('$keyPrefix-down'),
            icon: const Icon(Icons.remove),
            tooltip: 'Lower ${label.toLowerCase()} target',
            onPressed: canStep && v > range.min
                ? () => onChanged(
                    stepTemperature(v, -temperatureStep, range.min, range.max),
                  )
                : null,
          ),
          IconButton(
            key: Key('$keyPrefix-up'),
            icon: const Icon(Icons.add),
            tooltip: 'Raise ${label.toLowerCase()} target',
            onPressed: canStep && v < range.max
                ? () => onChanged(
                    stepTemperature(v, temperatureStep, range.min, range.max),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
