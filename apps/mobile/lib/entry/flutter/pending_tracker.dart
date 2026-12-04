import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/entities/channel.dart';
import '../../domain/entities/channel_action.dart';
import '../../domain/entities/channel_state.dart';

enum PendingStatus { pending, notConfirmed }

/// Tracks actions the cloud accepted (202) until a refresh confirms them.
/// One app-wide instance, shared by the channel list and every channel screen.
class PendingTracker extends ChangeNotifier {
  static const timeout = Duration(seconds: 30);
  static const _targetTolerance = 0.05;
  static const _shutTolerance = 2;

  final _entries = <int, _Entry>{};

  PendingStatus? statusOf(int channelId) => _entries[channelId]?.status;

  /// Marks [action] on [channelId] as pending, replacing any earlier entry.
  /// Only refreshes that started after [afterGeneration] can confirm it.
  void start(
    int channelId,
    ChannelAction action, {
    required int afterGeneration,
  }) {
    _entries[channelId]?.timer.cancel();
    late final _Entry entry;
    entry = _Entry(
      action,
      afterGeneration,
      Timer(timeout, () {
        entry.status = PendingStatus.notConfirmed;
        notifyListeners();
      }),
    );
    _entries[channelId] = entry;
    notifyListeners();
  }

  /// Clears the entries that [channels], a state fetched by the refresh
  /// numbered [startedAt], confirms.
  void onRefresh(List<Channel> channels, {required int startedAt}) {
    var changed = false;
    for (final c in channels) {
      final entry = _entries[c.id];
      if (entry != null &&
          startedAt > entry.afterGeneration &&
          _confirms(entry.action, c)) {
        entry.timer.cancel();
        _entries.remove(c.id);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  bool _confirms(ChannelAction action, Channel c) => switch (action) {
    TurnOn() => _isOn(c, true),
    TurnOff() => _isOn(c, false),
    SetTemperature(:final celsius) => switch (c.state) {
      ThermostatState(:final targetTemperature?) =>
        (targetTemperature - celsius).abs() <= _targetTolerance,
      _ => false,
    },
    SwitchToProgram() => _scheduleRunning(c, true),
    SwitchToManual() => _scheduleRunning(c, false),
    SetTemperatures(:final heat, :final cool) => switch (c.state) {
      ThermostatState(:final targetTemperature, :final targetCool) =>
        _within(heat, targetTemperature) && _within(cool, targetCool),
      _ => false,
    },
    ShutPartially(:final percent?) => switch (c.state) {
      ShutterState(:final shutPercent?) =>
        (shutPercent - percent).abs() <= _shutTolerance,
      _ => false,
    },
    SetLight() => switch (c.state) {
      LightState() => _lightMatches(action, c.state as LightState),
      _ => false,
    },
    Open() => _closed(c, false),
    Close() => _closed(c, true),
    Reveal() || Shut() || Stop() || ShutPartially() || OpenClose() => true,
  };

  /// A valve is confirmed by `closed`; any other state by the next refresh.
  bool _closed(Channel c, bool expected) => switch (c.state) {
    ValveState(:final closed) => closed == expected,
    _ => true,
  };

  bool _scheduleRunning(Channel c, bool expected) => switch (c.state) {
    ThermostatState(:final scheduleRunning) => scheduleRunning == expected,
    _ => false,
  };

  bool _within(double? sent, double? seen) =>
      sent == null || (seen != null && (seen - sent).abs() <= _targetTolerance);

  bool _lightMatches(SetLight a, LightState s) =>
      _near(a.brightness, s.brightness) &&
      _near(a.whiteTemperature, s.whiteTemperature) &&
      _near(a.colorBrightness, s.colorBrightness) &&
      (a.hue == null ||
          (s.hue != null && _hueDistance(a.hue!, s.hue!) <= _shutTolerance));

  bool _near(int? sent, int? seen) =>
      sent == null || (seen != null && (seen - sent).abs() <= _shutTolerance);

  int _hueDistance(int a, int b) {
    final d = (a - b).abs();
    return d < 360 - d ? d : 360 - d;
  }

  bool _isOn(Channel c, bool expected) => switch (c.state) {
    SwitchState(:final on) || LightState(:final on) => on == expected,
    ThermostatState(:final isOn) => isOn == expected,
    _ => false,
  };

  @override
  void dispose() {
    for (final e in _entries.values) {
      e.timer.cancel();
    }
    super.dispose();
  }
}

class _Entry {
  _Entry(this.action, this.afterGeneration, this.timer);

  final ChannelAction action;
  final int afterGeneration;
  final Timer timer;
  PendingStatus status = PendingStatus.pending;
}
