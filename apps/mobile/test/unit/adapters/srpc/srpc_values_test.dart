import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/srpc_proto.dart';
import 'package:ostoja_mobile/entry/adapters/srpc/srpc_values.dart';

Uint8List _bytes(List<int> head) =>
    Uint8List.fromList([...head, ...List.filled(8 - head.length, 0)]);

Uint8List _int32s(int a, int b) {
  final d = ByteData(8)
    ..setInt32(0, a, Endian.little)
    ..setInt32(4, b, Endian.little);
  return d.buffer.asUint8List();
}

Uint8List _double(double v) {
  final d = ByteData(8)..setFloat64(0, v, Endian.little);
  return d.buffer.asUint8List();
}

ChannelState? _decode(ChannelFunction f, Uint8List v, [int type = 0]) =>
    decodeSrpcValue(function: f, channelType: type, value: v);

void main() {
  group('switch', () {
    for (final f in [
      ChannelFunction.powerSwitch,
      ChannelFunction.lightSwitch,
      ChannelFunction.staircaseTimer,
    ]) {
      test('${f.name}: byte 0', () {
        expect(_decode(f, _bytes([1])), const SwitchState(on: true));
        expect(_decode(f, _bytes([0])), const SwitchState(on: false));
      });
    }
  });

  group('shutter', () {
    for (final f in [
      ChannelFunction.rollerShutter,
      ChannelFunction.rollerGarageDoor,
    ]) {
      test('${f.name}: position', () {
        for (final p in [0, 37, 100]) {
          expect(_decode(f, _bytes([p])), ShutterState(shutPercent: p));
        }
      });
      test('${f.name}: -1 and 110 leave the position null', () {
        expect(_decode(f, _bytes([0xFF])), const ShutterState());
        expect(_decode(f, _bytes([110])), const ShutterState());
      });
    }
  });

  group('climate', () {
    test('40 with a thermometer type reads a double', () {
      for (final t in [
        srpcChannelTypeThermometer,
        srpcChannelTypeThermometerDs18b20,
      ]) {
        expect(
          _decode(ChannelFunction.thermometer, _double(21.5), t),
          const ClimateState(temperature: 21.5),
        );
      }
    });
    test('40 with the humidity-and-temperature type reads int32s', () {
      expect(
        _decode(
          ChannelFunction.thermometer,
          _int32s(21500, 48250),
          srpcChannelTypeHumidityAndTempSensor,
        ),
        const ClimateState(temperature: 21.5),
      );
    });
    test('40 with an unknown type is not decoded', () {
      expect(_decode(ChannelFunction.thermometer, _double(1), 1), isNull);
    });
    test('45 reads temperature and humidity', () {
      expect(
        _decode(
          ChannelFunction.humidityAndTemperature,
          _int32s(21500, 48250),
          srpcChannelTypeHumidityAndTempSensor,
        ),
        const ClimateState(temperature: 21.5, humidity: 48.25),
      );
    });
    test('42 takes only the humidity', () {
      expect(
        _decode(
          ChannelFunction.humidity,
          _int32s(21500, 48250),
          srpcChannelTypeHumiditySensor,
        ),
        const ClimateState(humidity: 48.25),
      );
    });
    test('no-reading values become null', () {
      expect(
        _decode(
          ChannelFunction.humidityAndTemperature,
          _int32s(-273000, -1000),
          srpcChannelTypeHumidityAndTempSensor,
        ),
        const ClimateState(),
      );
      expect(
        _decode(
          ChannelFunction.thermometer,
          _double(-273),
          srpcChannelTypeThermometer,
        ),
        const ClimateState(),
      );
    });
  });

  test('dimmer: brightness byte 0, onOff byte 5', () {
    expect(
      _decode(ChannelFunction.dimmer, _bytes([60, 0, 0, 0, 0, 1])),
      const LightState(on: true, brightness: 60),
    );
    expect(
      _decode(ChannelFunction.dimmer, _bytes([60, 0, 0, 0, 0, 0])),
      const LightState(on: false, brightness: 60),
    );
  });

  test('dimmer: brightness above 100 is no reading, on/off stays', () {
    expect(
      _decode(ChannelFunction.dimmer, _bytes([101, 0, 0, 0, 0, 1])),
      const LightState(on: true),
    );
    expect(
      _decode(ChannelFunction.dimmer, _bytes([100, 0, 0, 0, 0, 1])),
      const LightState(on: true, brightness: 100),
    );
  });

  test('a non-finite thermometer double is no reading', () {
    for (final v in [double.nan, double.infinity, double.negativeInfinity]) {
      expect(
        _decode(
          ChannelFunction.thermometer,
          _double(v),
          srpcChannelTypeThermometer,
        ),
        const ClimateState(),
      );
    }
  });

  test('a function outside coverage returns null', () {
    expect(_decode(ChannelFunction.pumpSwitch, _bytes([1])), isNull);
    expect(_decode(ChannelFunction.rgbLighting, _bytes([1])), isNull);
  });

  test('only the plain online value is online', () {
    expect(srpcIsOnline(1), isTrue);
    expect(srpcIsOnline(0), isFalse);
    expect(srpcIsOnline(2), isFalse);
    expect(srpcIsOnline(3), isFalse);
    expect(srpcIsOnline(255), isFalse);
  });
}
