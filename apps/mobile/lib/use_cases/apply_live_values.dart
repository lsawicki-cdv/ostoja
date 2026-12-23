import '../domain/entities/channel.dart';
import '../domain/entities/channel_state.dart';
import '../domain/entities/live_coverage.dart';

class ApplyLiveValues {
  const ApplyLiveValues();

  /// Returns [channels] with the pushed state and online flag taken for
  /// covered functions. Fields the push does not carry (battery, signal, tilt,
  /// colour) stay as the channel has them; other channels stay as they are.
  List<Channel> call(
    List<Channel> channels,
    Map<int, ({ChannelState state, bool online})> values,
  ) => [
    for (final c in channels)
      if (isLiveCovered(c.function))
        if (values[c.id] case final v?)
          if (_merge(c.state, v.state) case final merged?)
            Channel(
              id: c.id,
              caption: c.caption,
              location: c.location,
              function: c.function,
              state: merged,
              online: v.online,
              actions: c.actions,
              temperatureRange: c.temperatureRange,
              schedule: c.schedule,
              heatCoolOffset: c.heatCoolOffset,
              userIconId: c.userIconId,
            )
          else
            c
        else
          c
      else
        c,
  ];

  /// Null when the kind is not handled or the pushed state is of another kind.
  ChannelState? _merge(ChannelState current, ChannelState pushed) =>
      switch ((current, pushed)) {
        (final SwitchState c, final SwitchState p) => SwitchState(
          on: p.on,
          batteryLevel: c.batteryLevel,
          signalStrength: c.signalStrength,
        ),
        (final ShutterState c, final ShutterState p) => ShutterState(
          shutPercent: p.shutPercent ?? c.shutPercent,
          tiltPercent: c.tiltPercent,
          notCalibrated: c.notCalibrated,
          batteryLevel: c.batteryLevel,
          signalStrength: c.signalStrength,
        ),
        (final LightState c, final LightState p) => LightState(
          on: p.on,
          brightness: p.brightness,
          whiteTemperature: c.whiteTemperature,
          hue: c.hue,
          colorBrightness: c.colorBrightness,
          batteryLevel: c.batteryLevel,
          signalStrength: c.signalStrength,
        ),
        (final ClimateState c, final ClimateState p) => ClimateState(
          temperature: p.temperature,
          humidity: p.humidity,
          batteryLevel: c.batteryLevel,
          signalStrength: c.signalStrength,
        ),
        _ => null,
      };
}
