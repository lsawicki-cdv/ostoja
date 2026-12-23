import 'package:flutter/material.dart';

import '../../../domain/entities/action_kind.dart';
import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/channel_function.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/user_icon.dart';
import '../channel_texts.dart';
import '../icons/channel_icon.dart';
import '../pending_tracker.dart';
import 'temperature_tint.dart';

/// Whether the card shows a row of buttons, which makes it span the row.
bool hasButtonRow(Channel channel) => const [
  ActionKind.reveal,
  ActionKind.shut,
  ActionKind.stop,
  ActionKind.open,
  ActionKind.close,
  ActionKind.openClose,
].any(channel.offers);

/// The message of a rejected action, under a card's buttons.
class ActionErrorLine extends StatelessWidget {
  const ActionErrorLine(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      const Icon(Icons.error_outline, size: 16),
      const SizedBox(width: 4),
      Flexible(child: Text(message)),
    ],
  );
}

/// "pending" or "Not confirmed by the device" under a card; nothing when [status] is null.
class PendingLine extends StatelessWidget {
  const PendingLine(this.status, {super.key});

  final PendingStatus? status;

  @override
  Widget build(BuildContext context) {
    final text = pendingText(status);
    return text == null ? const SizedBox.shrink() : Text(text);
  }
}

enum _Attention { none, alarm, warning }

/// A channel on the home screen: icon, caption, values, state lines, controls.
class ChannelCard extends StatelessWidget {
  const ChannelCard({
    super.key,
    required this.channel,
    required this.onAction,
    required this.onOpenThermostat,
    required this.onOpenMeter,
    this.onOpenHistory,
    this.onOpenCover,
    this.onOpenLight,
    this.onLongPress,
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

  /// Opens the history of a climate card, online or not.
  final VoidCallback? onOpenHistory;

  /// Opens the cover screen of a cover that can be set to a position.
  final VoidCallback? onOpenCover;

  /// Opens the light screen of a light that can be set.
  final VoidCallback? onOpenLight;

  /// Opens the rename sheet; works offline too.
  final VoidCallback? onLongPress;

  VoidCallback? get _onTap => switch (channel.state) {
    ElectricityMeterState() || ImpulseCounterState() => onOpenMeter,
    ClimateState() => onOpenHistory,
    ShutterState() =>
      channel.offers(ActionKind.shutPartially) ? onOpenCover : null,
    LightState() => channel.offers(ActionKind.setLight) ? onOpenLight : null,
    _ =>
      channel.offers(ActionKind.setTemperature) ||
              channel.offers(ActionKind.setTemperatures)
          ? onOpenThermostat
          : null,
  };

  _Attention get _attention => switch (channel.state) {
    BinaryState(:final hi) when hi == true && _alarmSensor => _Attention.alarm,
    ValveState(:final flooding) when flooding == true => _Attention.alarm,
    TankState(:final alarm, :final invalidSensor, :final warning) =>
      alarm == true || invalidSensor == true
          ? _Attention.alarm
          : warning == true
          ? _Attention.warning
          : _Attention.none,
    _ => _Attention.none,
  };

  bool get _alarmSensor => switch (channel.function) {
    ChannelFunction.floodSensor ||
    ChannelFunction.noLiquidSensor ||
    ChannelFunction.containerLevelSensor => true,
    _ => false,
  };

  double? get _tintTemperature => switch (channel.state) {
    ThermostatState(:final temperature) => temperature,
    ClimateState(:final temperature)
        when channel.function != ChannelFunction.humidity =>
      temperature,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final c = channel;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final attention = _attention;
    final (color, onColor) = switch (attention) {
      _Attention.alarm => (scheme.errorContainer, scheme.onErrorContainer),
      _Attention.warning => (
        scheme.tertiaryContainer,
        scheme.onTertiaryContainer,
      ),
      _Attention.none => (
        cardSurface(scheme, online: c.online, celsius: _tintTemperature),
        c.online ? scheme.onSurface : scheme.onSurfaceVariant,
      ),
    };
    final valueColor = c.online ? onColor : scheme.onSurfaceVariant;
    final secondary = cardSecondary(c);
    final activity = c.online && c.state is ThermostatState
        ? (c.state as ThermostatState).activity
        : null;
    final valueStyle = theme.textTheme.headlineSmall?.copyWith(
      color: valueColor,
    );
    final onTap = _onTap;
    // An offline channel's stored value is old.
    final signal = c.online ? c.state.signalStrength : null;
    return Card(
      key: Key('channel-card-${c.id}'),
      color: color,
      margin: EdgeInsets.zero,
      shape: activity == null
          ? null
          : RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                width: 2,
                color: activity == ThermostatActivity.heating
                    ? heatingAccent
                    : coolingAccent,
              ),
            ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        onLongPress: onLongPress,
        // The caption node below carries the label and the tap action.
        excludeFromSemantics: true,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: onColor),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    ChannelIcon(channel: c, userIcon: userIcon),
                    Expanded(
                      child: Wrap(
                        alignment: WrapAlignment.end,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          if (c.state.batteryLevel case final level?)
                            _battery(level),
                          if (signal != null)
                            ExcludeSemantics(child: _signal(signal)),
                          ?_control(),
                          if (onTap != null) const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Semantics(
                  container: true,
                  button: onTap != null,
                  onTap: onTap,
                  onLongPress: onLongPress,
                  hint: onLongPress == null ? null : 'Rename',
                  label:
                      '${c.caption}, ${tileValueText(c)}'
                      '${activity == null ? '' : ', ${thermostatActivityWord(activity)}'}'
                      '${signal == null ? '' : ', signal $signal %'}',
                  excludeSemantics: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.caption,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (activity == null)
                        Text(cardPrimary(c), style: valueStyle)
                      else
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(cardPrimary(c), style: valueStyle),
                            Icon(
                              activity == ThermostatActivity.heating
                                  ? Icons.local_fire_department
                                  : Icons.ac_unit,
                              color: valueColor,
                            ),
                          ],
                        ),
                      if (secondary != null)
                        Text(
                          secondary,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: valueColor,
                          ),
                        ),
                    ],
                  ),
                ),
                if (!c.online) const Text('offline'),
                if (pending != null) PendingLine(pending),
                if (actionError != null) ActionErrorLine(actionError!),
                if (hasButtonRow(c)) _buttons(),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _battery(int level) => _level(Icons.battery_full, level);

  Widget _signal(int percent) => _level(switch (percent) {
    <= 33 => Icons.signal_cellular_alt_1_bar,
    <= 66 => Icons.signal_cellular_alt_2_bar,
    _ => Icons.signal_cellular_alt,
  }, percent);

  Widget _level(IconData icon, int percent) => Padding(
    padding: const EdgeInsets.only(right: 8),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16),
        const SizedBox(width: 4),
        Text('$percent %'),
      ],
    ),
  );

  Widget? _control() {
    final c = channel;
    if (!c.offers(ActionKind.turnOn) || !c.offers(ActionKind.turnOff)) {
      return null;
    }
    return Semantics(
      label: c.caption,
      child: Switch(
        value: switch (c.state) {
          SwitchState(:final on) || LightState(:final on) => on ?? false,
          ThermostatState(:final isOn) => isOn ?? false,
          _ => false,
        },
        onChanged: c.online
            ? (v) => onAction(v ? const TurnOn() : const TurnOff())
            : null,
      ),
    );
  }

  Widget _buttons() {
    final channel = this.channel;
    final blocked = switch (channel.state) {
      ValveState(:final canOpen) => !canOpen,
      _ => false,
    };
    String label(ActionKind k) => actionLabel(channel.function, k);
    Widget button(
      ActionKind kind,
      ChannelAction action, {
      bool enabled = true,
    }) => TextButton(
      onPressed: channel.online && enabled ? () => onAction(action) : null,
      child: Text(label(kind)),
    );
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (channel.offers(ActionKind.reveal))
          button(ActionKind.reveal, const Reveal()),
        if (channel.offers(ActionKind.shut))
          button(ActionKind.shut, const Shut()),
        if (channel.offers(ActionKind.stop))
          button(ActionKind.stop, const Stop()),
        if (channel.offers(ActionKind.open))
          button(ActionKind.open, const Open(), enabled: !blocked),
        if (channel.offers(ActionKind.close))
          button(ActionKind.close, const Close()),
        if (channel.offers(ActionKind.openClose))
          button(ActionKind.openClose, const OpenClose()),
        if (blocked) const Text('Open it at the valve'),
      ],
    );
  }
}
