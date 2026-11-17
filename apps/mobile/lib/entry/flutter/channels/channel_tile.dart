import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/channel_function.dart';
import '../channel_texts.dart';
import '../pending_tracker.dart';

class ChannelTile extends StatelessWidget {
  const ChannelTile({
    super.key,
    required this.channel,
    required this.onAction,
    required this.onOpenThermostat,
    this.pending,
    this.actionError,
  });

  final Channel channel;
  final PendingStatus? pending;
  final String? actionError;
  final void Function(ChannelAction action) onAction;
  final VoidCallback onOpenThermostat;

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
      title: Text(c.caption),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Opacity(opacity: enabled ? 1 : 0.5, child: Text(lines.first)),
          for (final l in lines.skip(1)) Text(l),
          if (actionError != null)
            Text(
              actionError!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          if (c.function.offers(const Stop())) _shutterButtons(),
        ],
      ),
      trailing: _trailing(),
      onTap: c.function.offers(const SetTemperature(0))
          ? onOpenThermostat
          : null,
    );
  }

  String _value() {
    final s = channel.state;
    return switch (channel.function) {
      ChannelFunction.thermometer => formatTemperature(s.temperature),
      ChannelFunction.humidityAndTemperature =>
        '${formatTemperature(s.temperature)}, ${s.humidity == null ? 'unknown' : '${s.humidity!.toStringAsFixed(0)} %'}',
      ChannelFunction.powerSwitch ||
      ChannelFunction.lightSwitch ||
      ChannelFunction.pumpSwitch ||
      ChannelFunction.heatOrColdSourceSwitch => switch (s.on) {
        true => 'on',
        false => 'off',
        null => 'unknown',
      },
      ChannelFunction.rollerShutter =>
        s.shutPercent == null ? 'unknown' : 'Shut ${s.shutPercent} %',
      ChannelFunction.thermostat =>
        s.targetTemperature == null
            ? '${formatTemperature(s.temperature)}, no target set'
            : '${formatTemperature(s.temperature)}, target ${formatTemperature(s.targetTemperature)}',
      _ => 'unsupported in this version', // new functions: until T10
    };
  }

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
      value: c.state.on ?? false,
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
