import '../domain/entities/channel.dart';
import '../domain/entities/channel_state.dart';
import '../domain/entities/weekly_schedule.dart';
import '../domain/repositories/channel_repository.dart';

/// The edited schedule breaks a rule the cloud or the editor relies on.
class InvalidSchedule implements Exception {
  const InvalidSchedule(this.reason);

  final String reason;

  @override
  String toString() => 'InvalidSchedule: $reason';
}

class SaveSchedule {
  const SaveSchedule(this._repository);

  static const _quarters = 672;
  static const _defaultRange = (min: 5.0, max: 30.0);

  final ChannelRepository _repository;

  /// [channel] is the channel as loaded; [edited] carries its `source`.
  Future<void> call(Channel channel, WeeklySchedule edited) async {
    final loaded = channel.schedule;
    if (loaded == null) throw const InvalidSchedule('no loaded schedule');
    _validate(channel, loaded, edited);
    await _repository.saveSchedule(channel.id, edited);
  }

  void _validate(
    Channel channel,
    WeeklySchedule loaded,
    WeeklySchedule edited,
  ) {
    if (edited.quarters.length != _quarters) {
      throw const InvalidSchedule('quarters');
    }
    final keys = edited.programs.keys.toSet();
    if (edited.quarters.any((q) => q != 0 && !keys.contains(q))) {
      throw const InvalidSchedule('unknown program in quarters');
    }
    if (keys.length != loaded.programs.length ||
        !keys.containsAll(loaded.programs.keys)) {
      throw const InvalidSchedule('program keys');
    }
    final range = channel.temperatureRange ?? _defaultRange;
    final offset = channel.heatCoolOffset ?? 0;
    for (final MapEntry(key: key, value: program) in edited.programs.entries) {
      final before = loaded.programs[key]!;
      if (program.mode != before.mode) throw InvalidSchedule('mode of $key');
      if (program == before) continue;
      final heat = program.heat;
      final cool = program.cool;
      bool inRange(double? v) => v != null && v >= range.min && v <= range.max;
      final ok = switch (program.mode) {
        ThermostatMode.heat => inRange(heat),
        ThermostatMode.cool => inRange(cool),
        ThermostatMode.heatCool =>
          inRange(heat) && inRange(cool) && heat! <= cool! - offset,
        ThermostatMode.off || ThermostatMode.notSet => true,
      };
      if (!ok) throw InvalidSchedule('setpoints of $key');
    }
  }
}
