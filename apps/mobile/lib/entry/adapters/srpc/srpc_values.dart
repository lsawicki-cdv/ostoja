import 'dart:typed_data';

import '../../../domain/entities/channel_function.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/live_coverage.dart';
import 'srpc_proto.dart';

/// Whether an `online` byte means online. Only the plain value counts; 0,
/// "online but not available" and every other value are offline.
bool srpcIsOnline(int online) => online == srpcOnline;

/// Decodes a channel's 8-byte value into the state kind of its [function], or
/// null when the function is not covered or the layout is unknown. Fields
/// SRPC does not carry stay at their defaults; `ApplyLiveValues` keeps the
/// REST ones.
ChannelState? decodeSrpcValue({
  required ChannelFunction function,
  required int channelType,
  required Uint8List value,
}) {
  if (!isLiveCovered(function) || value.length < srpcChannelValueSize) {
    return null;
  }
  final data = ByteData.sublistView(value);
  switch (function) {
    case ChannelFunction.powerSwitch ||
        ChannelFunction.lightSwitch ||
        ChannelFunction.staircaseTimer:
      return SwitchState(on: value[0] != 0);
    case ChannelFunction.rollerShutter || ChannelFunction.rollerGarageDoor:
      final position = data.getInt8(0);
      return ShutterState(
        shutPercent: position >= 0 && position <= 100 ? position : null,
      );
    case ChannelFunction.dimmer:
      return LightState(
        on: value[5] != 0,
        brightness: value[0] <= 100 ? value[0] : null,
      );
    case ChannelFunction.thermometer:
      return switch (channelType) {
        srpcChannelTypeThermometer ||
        srpcChannelTypeThermometerDs18b20 => ClimateState(
          temperature: _temperature(data.getFloat64(0, Endian.little)),
        ),
        srpcChannelTypeHumidityAndTempSensor => ClimateState(
          temperature: _temperature(data.getInt32(0, Endian.little) / 1000),
        ),
        _ => null,
      };
    case ChannelFunction.humidity:
      return ClimateState(humidity: _humidity(data));
    case ChannelFunction.humidityAndTemperature:
      return ClimateState(
        temperature: _temperature(data.getInt32(0, Endian.little) / 1000),
        humidity: _humidity(data),
      );
    default:
      return null;
  }
}

// -273 is "no reading".
double? _temperature(double v) => v.isFinite && v > -273 ? v : null;

// A negative humidity (-1) is "no reading".
double? _humidity(ByteData data) {
  final v = data.getInt32(4, Endian.little) / 1000;
  return v < 0 ? null : v;
}
