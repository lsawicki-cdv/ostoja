import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';

const _token = 'test-token';

void main() {
  late FakeSuplaCloud cloud;
  late CloudAccount account;
  late SuplaCloudRestClient client;

  Future<void> control(String path, [Map<String, Object?>? body]) async {
    final r = await http.post(
      Uri.parse('${cloud.url}/_control/$path'),
      body: body == null ? null : jsonEncode(body),
    );
    expect(r.statusCode, 204);
  }

  setUp(() async {
    cloud = await FakeSuplaCloud.start(token: _token);
    account = CloudAccount(baseUrl: Uri.parse(cloud.url), token: _token);
    client = SuplaCloudRestClient(account);
  });

  tearDown(() => cloud.close());

  Future<Channel> byFunction(ChannelFunction f) async =>
      (await client.listChannels()).firstWhere((c) => c.function == f);

  group('verify', () {
    test('returns the scopes the token grants', () async {
      await cloud.close();
      cloud = await FakeSuplaCloud.start(
        token: _token,
        scopes: ['channels_r', 'channels_ea', 'locations_r'],
      );
      account = CloudAccount(baseUrl: Uri.parse(cloud.url), token: _token);
      client = SuplaCloudRestClient(account);
      expect(await client.verify(account), {
        'channels_r',
        'channels_ea',
        'locations_r',
      });
    });
  });

  group('listChannels', () {
    test('maps functions, locations and online', () async {
      final channels = await client.listChannels();
      expect(channels, isNotEmpty);
      final functions = channels.map((c) => c.function).toSet();
      expect(
        functions,
        containsAll([
          ChannelFunction.thermostat,
          ChannelFunction.thermometer,
          ChannelFunction.rollerShutter,
          ChannelFunction.powerSwitch,
          ChannelFunction.lightSwitch,
          ChannelFunction.pumpSwitch,
          ChannelFunction.heatOrColdSourceSwitch,
          ChannelFunction.unsupported,
        ]),
      );
      expect(channels.any((c) => c.online), isTrue);
      expect(channels.every((c) => c.location.id > 0), isTrue);
    });

    test('maps thermostat temperature, target and range', () async {
      final t = (await client.listChannels())
          .where((c) => c.function == ChannelFunction.thermostat)
          .toList();
      expect(t, isNotEmpty);
      final withTarget = t.firstWhere(
        (c) => (c.state as ThermostatState).targetTemperature != null,
      );
      expect((withTarget.state as ThermostatState).temperature, isNotNull);
      expect(withTarget.temperatureRange, (min: 0.0, max: 40.0));
    });

    test('maps a thermostat without a target to a null target', () async {
      final t = (await client.listChannels()).where(
        (c) => c.function == ChannelFunction.thermostat,
      );
      expect(
        t.any((c) => (c.state as ThermostatState).targetTemperature == null),
        isTrue,
      );
    });

    test('maps shutter percent and thermometer temperature', () async {
      expect(
        ((await byFunction(ChannelFunction.rollerShutter)).state
                as ShutterState)
            .shutPercent,
        isNotNull,
      );
      expect(
        ((await byFunction(ChannelFunction.thermometer)).state as ClimateState)
            .temperature,
        isNotNull,
      );
    });

    test(
      'maps pump and heat-or-cold switch state.on, absent as null',
      () async {
        final ons = (await client.listChannels())
            .where(
              (c) =>
                  c.function == ChannelFunction.pumpSwitch ||
                  c.function == ChannelFunction.heatOrColdSourceSwitch,
            )
            .map((c) => (c.state as SwitchState).on);
        expect(ons, contains(isNotNull));
        expect(ons, contains(isNull));
      },
    );

    test('maps the temperature range of a thermometer to null', () async {
      expect(
        (await byFunction(ChannelFunction.thermometer)).temperatureRange,
        isNull,
      );
    });
  });

  group('channelStates', () {
    test('returns state per channel id', () async {
      final shutter = await byFunction(ChannelFunction.rollerShutter);
      final states = await client.channelStates({shutter.id: shutter.function});
      expect(
        (states[shutter.id]!.state as ShutterState).shutPercent,
        (shutter.state as ShutterState).shutPercent,
      );
      expect(states[shutter.id]!.online, isTrue);
    });

    test('merges the device connected flag', () async {
      final shutter = await byFunction(ChannelFunction.rollerShutter);
      final reply = await http.get(
        Uri.parse('${cloud.url}/api/3/channels/states'),
        headers: {'Authorization': 'Bearer $_token'},
      );
      final device = (jsonDecode(reply.body)['devices'] as List).first;
      await control('devices/${device['id']}/offline');
      final states = await client.channelStates({shutter.id: shutter.function});
      expect(states[shutter.id]!.online, isFalse);
    });
  });

  group('execute', () {
    Future<T> after<T extends ChannelState>(
      ChannelFunction f,
      ChannelAction a,
    ) async {
      final c = await byFunction(f);
      await client.execute(c.id, a);
      return (await client.channelStates({c.id: f}))[c.id]!.state as T;
    }

    test('TurnOn sends TURN_ON', () async {
      expect(
        (await after<SwitchState>(
          ChannelFunction.powerSwitch,
          const TurnOn(),
        )).on,
        isTrue,
      );
    });

    test('TurnOff sends TURN_OFF', () async {
      expect(
        (await after<SwitchState>(
          ChannelFunction.lightSwitch,
          const TurnOff(),
        )).on,
        isFalse,
      );
    });

    test('Reveal sends REVEAL', () async {
      expect(
        (await after<ShutterState>(
          ChannelFunction.rollerShutter,
          const Reveal(),
        )).shutPercent,
        0,
      );
    });

    test('Shut sends SHUT', () async {
      expect(
        (await after<ShutterState>(
          ChannelFunction.rollerShutter,
          const Shut(),
        )).shutPercent,
        100,
      );
    });

    test('Stop sends STOP', () async {
      final c = await byFunction(ChannelFunction.rollerShutter);
      await client.execute(c.id, const Stop());
    });

    test(
      'SetTemperature sends HVAC_SET_TEMPERATURE with temperature',
      () async {
        expect(
          (await after<ThermostatState>(
            ChannelFunction.thermostat,
            const SetTemperature(21.5),
          )).targetTemperature,
          21.5,
        );
      },
    );

    test('an action the cloud refuses is ActionRejected', () async {
      final c = await byFunction(ChannelFunction.thermometer);
      expect(
        client.execute(c.id, const TurnOn()),
        throwsA(isA<ActionRejected>()),
      );
    });
  });

  group('errors', () {
    test('401 from a revoked token is Unauthorized', () async {
      await control('revoke-token');
      expect(client.listChannels(), throwsA(isA<Unauthorized>()));
      expect(client.verify(account), throwsA(isA<Unauthorized>()));
    });

    test('403 is Unauthorized', () async {
      await control('fail', {'status': 403});
      expect(client.channelStates(const {}), throwsA(isA<Unauthorized>()));
    });

    test('500 is ServerError', () async {
      await control('fail', {'status': 500});
      expect(client.listChannels(), throwsA(isA<ServerError>()));
    });

    test('a slow answer is NotReachable', () async {
      final slow = SuplaCloudRestClient(
        account,
        timeout: const Duration(milliseconds: 200),
      );
      await control('fail', {'status': 200, 'delayMs': 500});
      expect(slow.listChannels(), throwsA(isA<NotReachable>()));
    });

    test('connection refused is NotReachable', () async {
      final socket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final port = socket.port;
      await socket.close();
      final dead = SuplaCloudRestClient(
        CloudAccount(
          baseUrl: Uri.parse('http://127.0.0.1:$port'),
          token: _token,
        ),
      );
      expect(dead.listChannels(), throwsA(isA<NotReachable>()));
    });

    test('an error message never holds the token', () async {
      await control('fail', {'status': 500});
      try {
        await client.listChannels();
        fail('expected ServerError');
      } on ServerError catch (e) {
        expect(e.toString(), isNot(contains(_token)));
      }
    });
  });

  group('unexpected 2xx and 4xx answers', () {
    final account = CloudAccount(
      baseUrl: Uri.parse('https://cloud.example'),
      token: _token,
    );
    SuplaCloudRestClient answering(int status, String body) =>
        SuplaCloudRestClient(
          account,
          httpClient: MockClient((_) async => http.Response(body, status)),
        );

    final calls = <String, Future<Object?> Function(SuplaCloudRestClient)>{
      'listChannels': (c) => c.listChannels(),
      'channelStates': (c) => c.channelStates(const {}),
      'verify': (c) => c.verify(account),
    };

    for (final MapEntry(key: name, value: call) in calls.entries) {
      for (final body in ['<html>maintenance</html>', '{}']) {
        test('$name with a 200 body $body is ServerError', () {
          expect(call(answering(200, body)), throwsA(isA<ServerError>()));
        });
      }
      test('$name with a 404 is ServerError', () {
        expect(call(answering(404, '{}')), throwsA(isA<ServerError>()));
      });
    }

    test('listChannels with invalid UTF-8 bytes is ServerError', () {
      final client = SuplaCloudRestClient(
        account,
        httpClient: MockClient(
          (_) async => http.Response.bytes(
            [0xff, 0xfe],
            200,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      expect(client.listChannels(), throwsA(isA<ServerError>()));
    });

    test('listChannels ignores a malformed Content-Type', () {
      final client = SuplaCloudRestClient(
        account,
        httpClient: MockClient(
          (_) async => http.Response.bytes(
            utf8.encode('[]'),
            200,
            headers: {'content-type': ';;;'},
          ),
        ),
      );
      expect(client.listChannels(), completion(isEmpty));
    });

    test('execute ignores an undecodable 202 body', () async {
      final client = SuplaCloudRestClient(
        account,
        httpClient: MockClient(
          (_) async => http.Response.bytes(
            [0xff],
            202,
            headers: {'content-type': 'application/json'},
          ),
        ),
      );
      await expectLater(client.execute(1, const Stop()), completes);
    });

    test(
      'channelStates parses with the given function, ignores other ids',
      () async {
        const body =
            '{"states":[{"id":1,"state":{"on":true}},'
            '{"id":2,"state":{"shut":40}},{"id":3,"state":{"on":true}}],'
            '"devices":[]}';
        final states = await answering(200, body).channelStates(const {
          1: ChannelFunction.powerSwitch,
          2: ChannelFunction.rollerShutter,
        });
        expect(states.keys, {1, 2});
        expect(states[1]!.state, const SwitchState(on: true));
        expect(states[2]!.state, const ShutterState(shutPercent: 40));
      },
    );

    test('channelStates gives UnsupportedState to other functions', () async {
      const body = '{"states":[{"id":1,"state":{"on":"x"}}],"devices":[]}';
      final states = await answering(
        200,
        body,
      ).channelStates(const {1: ChannelFunction.unsupported});
      expect(states[1]!.state, const UnsupportedState());
    });

    group('userIconId', () {
      Future<int?> iconIdOf(String json) async {
        final body =
            '[{"id":1,"functionId":130,"state":{},"location":{"id":1}$json}]';
        return (await answering(200, body).listChannels()).single.userIconId;
      }

      test('is read as an int', () async {
        expect(await iconIdOf(',"userIconId":12'), 12);
      });

      test('is null when absent or null', () async {
        expect(await iconIdOf(''), isNull);
        expect(await iconIdOf(',"userIconId":null'), isNull);
      });

      test('of the wrong type is ServerError', () {
        expect(iconIdOf(',"userIconId":"a"'), throwsA(isA<ServerError>()));
      });
    });

    test('a non-finite number in a state is ServerError', () {
      const body = '{"states":[{"id":1,"state":{"shut":1e999}}],"devices":[]}';
      expect(
        answering(
          200,
          body,
        ).channelStates(const {1: ChannelFunction.rollerShutter}),
        throwsA(isA<ServerError>()),
      );
    });
  });
}
