import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/channel_function.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/user_icon.dart';
import '../channel_texts.dart';
import '../icons/channel_icon.dart';
import '../pending_tracker.dart';

class ChannelTile extends StatelessWidget {
  const ChannelTile({
    super.key,
    required this.channel,
    required this.onAction,
    required this.onOpenThermostat,
    required this.onOpenMeter,
    this.onOpenHistory,
    this.userIcon,
    this.pending,
    this.actionError,
  });

  final Channel channel;
  final UserIcon? userIcon;
  final PendingStatus? pending;
  final String? actionError;
  final void Function(ChannelAction action) onAction;
  final VoidCallback onOpenThermostat;
  final VoidCallback onOpenMeter;

  /// Opens the history of a climate tile, online or not.
  final VoidCallback? onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final c = channel;
    final enabled = c.online;
    final lines = <String>[
      _value(),
      if (!c.online) 'offline',
      ?pendingText(pending),
    ];
    return ListTile(
      leading: ChannelIcon(channel: c, userIcon: userIcon),
      title: Text(c.caption),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Opacity(opacity: enabled ? 1 : 0.5, child: Text(lines.first)),
          for (final l in lines.skip(1)) Text(l),
          if (c.state.batteryLevel case final level?) _battery(level),
          if (actionError != null)
            Text(
              actionError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (c.function.offers(const Stop())) _shutterButtons(),
        ],
      ),
      trailing: _trailing(),
      onTap: switch (c.state) {
        ElectricityMeterState() || ImpulseCounterState() => onOpenMeter,
        ClimateState() => onOpenHistory,
        _ =>
          c.function.offers(const SetTemperature(0)) ? onOpenThermostat : null,
      },
    );
  }

  String _value() => switch (channel.state) {
    ClimateState(:final temperature, :final humidity) =>
      switch (channel.function) {
        ChannelFunction.humidity => formatHumidity(humidity),
        ChannelFunction.humidityAndTemperature =>
          '${formatTemperature(temperature)}, ${formatHumidity(humidity)}',
        _ => formatTemperature(temperature),
      },
    SwitchState(:final on) => switch (on) {
      true => 'on',
      false => 'off',
      null => 'unknown',
    },
    ShutterState(:final shutPercent) =>
      shutPercent == null ? 'unknown' : 'Shut $shutPercent %',
    ThermostatState(:final temperature, :final targetTemperature) =>
      targetTemperature == null
          ? '${formatTemperature(temperature)}, no target set'
          : '${formatTemperature(temperature)}, target ${formatTemperature(targetTemperature)}',
    ScalarState(:final value) => formatScalar(channel.function, value),
    BinaryState(:final hi) => formatBinary(channel.function, hi),
    final TankState s => formatTank(s),
    final ElectricityMeterState s => formatElectricityMeter(s),
    final ImpulseCounterState s => formatImpulseCounter(s),
    UnsupportedState() => 'unsupported in this version',
  };

  Widget _battery(int level) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Icon(Icons.battery_full, size: 16),
      const SizedBox(width: 4),
      Text('$level %'),
    ],
  );

  Widget? _trailing() {
    final c = channel;
    if (!c.function.isControllable) {
      return null;
    }
    if (!c.function.offers(const TurnOn())) {
      return c.function.offers(const SetTemperature(0))
          ? const Icon(Icons.chevron_right)
          : null;
    }
    return Switch(
      value: switch (c.state) {
        SwitchState(:final on) => on ?? false,
        _ => false,
      },
      onChanged: c.online
          ? (v) => onAction(v ? const TurnOn() : const TurnOff())
          : null,
    );
  }

  Widget _shutterButtons() {
    VoidCallback? on(ChannelAction a) =>
        channel.online ? () => onAction(a) : null;
    return Row(
      children: [
        TextButton(onPressed: on(const Reveal()), child: const Text('Reveal')),
        TextButton(onPressed: on(const Shut()), child: const Text('Shut')),
        TextButton(onPressed: on(const Stop()), child: const Text('Stop')),
      ],
    );
  }
}
