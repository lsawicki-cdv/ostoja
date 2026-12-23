import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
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
        scopes: ['channels_r', 'channels_rw', 'channels_ea', 'locations_r'],
      );
      account = CloudAccount(baseUrl: Uri.parse(cloud.url), token: _token);
      client = SuplaCloudRestClient(account);
      expect(await client.verify(account), {
        'channels_r',
        'channels_rw',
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

    test('a recorded roller shutter lists its possible actions', () async {
      expect((await byFunction(ChannelFunction.rollerShutter)).actions, {
        ActionKind.reveal,
        ActionKind.shut,
        ActionKind.stop,
        ActionKind.shutPartially,
      });
    });

    test('a thermostat keeps only the actions the app knows', () async {
      final t = await byFunction(ChannelFunction.thermostat);
      expect(t.actions, {
        ActionKind.turnOn,
        ActionKind.turnOff,
        ActionKind.switchToProgram,
        ActionKind.switchToManual,
        ActionKind.setTemperature,
      });
      expect(t.offers(ActionKind.turnOn), isTrue);
      expect(t.offers(ActionKind.setTemperature), isTrue);
    });

    test(
      'the heat/cool thermostat loads with targets and a schedule',
      () async {
        final t = await byFunction(ChannelFunction.thermostatHeatCool);
        final state = t.state as ThermostatState;
        expect(state.mode, ThermostatMode.heatCool);
        expect(state.targetTemperature, 20);
        expect(state.targetCool, 24);
        expect(state.temperature, 22);
        expect(t.heatCoolOffset, 2);
        expect(t.temperatureRange, (min: 5.0, max: 30.0));
        expect(t.actions, {
          ActionKind.turnOn,
          ActionKind.turnOff,
          ActionKind.switchToProgram,
          ActionKind.switchToManual,
          ActionKind.setTemperatures,
        });
        final monday = t.schedule!.day(DateTime.monday);
        expect(monday, const [
          ScheduleRange(start: 0, end: 360, program: 2),
          ScheduleRange(start: 360, end: 480, program: 1),
          ScheduleRange(start: 480, end: 960, program: 2),
          ScheduleRange(start: 960, end: 1320, program: 1),
          ScheduleRange(start: 1320, end: 1440, program: 2),
        ]);
      },
    );

    group('possibleActions of any shape', () {
      Future<Set<ActionKind>> actionsOf(Object? possible) async {
        final mock = SuplaCloudRestClient(
          account,
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode([
                {
                  'id': 1,
                  'functionId': 130,
                  'state': {'connected': true, 'on': false},
                  'possibleActions': ?possible,
                },
              ]),
              200,
            ),
          ),
        );
        return (await mock.listChannels()).single.actions;
      }

      test('a missing list gives an empty set', () async {
        expect(await actionsOf(null), isEmpty);
      });

      test('a non-list gives an empty set', () async {
        expect(await actionsOf('TURN_ON'), isEmpty);
        expect(await actionsOf({'name': 'TURN_ON'}), isEmpty);
      });

      test('an item without a string name is skipped', () async {
        expect(
          await actionsOf([
            {'name': 5},
            {'id': 10},
            'TURN_ON',
            {'name': 'TURN_OFF'},
          ]),
          {ActionKind.turnOff},
        );
      });

      test(
        'SET_RGBW_PARAMETERS gives setLight; TOGGLE and COPY are ignored',
        () async {
          expect(
            await actionsOf([
              {'name': 'TURN_ON'},
              {'name': 'SET_RGBW_PARAMETERS'},
              {'name': 'TOGGLE'},
              {'name': 'COPY'},
            ]),
            {ActionKind.turnOn, ActionKind.setLight},
          );
        },
      );

      test('OPEN, CLOSE and OPEN_CLOSE give the three kinds', () async {
        expect(
          await actionsOf([
            {'name': 'OPEN'},
            {'name': 'CLOSE'},
            {'name': 'OPEN_CLOSE'},
          ]),
          {ActionKind.open, ActionKind.close, ActionKind.openClose},
        );
      });

      test('unknown names are ignored', () async {
        expect(
          await actionsOf([
            {'name': 'TURN_ON'},
            {'name': 'TOGGLE'},
          ]),
          {ActionKind.turnOn},
        );
      });

      test('the three thermostat action names map to their kinds', () async {
        expect(
          await actionsOf([
            {'name': 'SWITCH_TO_PROGRAM_MODE'},
            {'name': 'SWITCH_TO_MANUAL_MODE'},
            {'name': 'HVAC_SET_TEMPERATURES'},
          ]),
          {
            ActionKind.switchToProgram,
            ActionKind.switchToManual,
            ActionKind.setTemperatures,
          },
        );
      });
    });

    test('the six cover functions load as shutter-kind channels', () async {
      final channels = await client.listChannels();
      const tilted = {
        ChannelFunction.facadeBlind,
        ChannelFunction.verticalBlind,
      };
      for (final f in [
        ChannelFunction.roofWindow,
        ChannelFunction.facadeBlind,
        ChannelFunction.terraceAwning,
        ChannelFunction.projectorScreen,
        ChannelFunction.curtain,
        ChannelFunction.verticalBlind,
      ]) {
        final of = channels.where((c) => c.function == f).toList();
        expect(of, isNotEmpty, reason: '$f');
        for (final c in of) {
          expect(c.state, isA<ShutterState>(), reason: '$f');
          expect(c.offers(ActionKind.shutPartially), isTrue, reason: '$f');
          final state = c.state as ShutterState;
          expect(state.tiltPercent, tilted.contains(f) ? 0 : isNull);
        }
      }
    });

    test('the five lights load as light-kind channels', () async {
      final channels = await client.listChannels();
      const parts = {
        ChannelFunction.dimmer: (true, false, false),
        ChannelFunction.dimmerCct: (true, true, false),
        ChannelFunction.rgbLighting: (false, false, true),
        ChannelFunction.dimmerAndRgb: (true, false, true),
        ChannelFunction.dimmerCctAndRgb: (true, true, true),
      };
      for (final MapEntry(key: f, value: (dim, cct, rgb)) in parts.entries) {
        final c = channels.singleWhere((c) => c.function == f);
        expect(c.offers(ActionKind.setLight), isTrue, reason: '$f');
        final state = c.state as LightState;
        expect(state.on, isTrue, reason: '$f');
        expect(state.brightness, dim ? 60 : isNull, reason: '$f');
        expect(state.whiteTemperature, cct ? 50 : isNull, reason: '$f');
        expect(state.hue, rgb ? 120 : isNull, reason: '$f');
        expect(state.colorBrightness, rgb ? 80 : isNull, reason: '$f');
      }
    });

    test('the staircase timer loads as a switch', () async {
      final c = (await client.listChannels()).singleWhere(
        (c) => c.function == ChannelFunction.staircaseTimer,
      );
      expect(c.state, isA<SwitchState>());
      expect(c.offers(ActionKind.turnOn), isTrue);
      expect(c.offers(ActionKind.turnOff), isTrue);
      expect(c.offers(ActionKind.setLight), isFalse);
    });

    test('an uncalibrated curtain has no position', () async {
      final curtains = (await client.listChannels())
          .where((c) => c.function == ChannelFunction.curtain)
          .map((c) => c.state as ShutterState)
          .toList();
      expect(curtains, hasLength(2));
      expect(curtains.where((s) => s.notCalibrated).single.shutPercent, isNull);
      expect(curtains.where((s) => !s.notCalibrated).single.shutPercent, 0);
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

    test('SetLight sends SET_RGBW_PARAMETERS', () async {
      final state = await after<LightState>(
        ChannelFunction.dimmer,
        SetLight(brightness: 40),
      );
      expect(state.brightness, 40);
    });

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

    group('weekly schedule and heat/cool offset', () {
      Future<Channel> load(Map<String, Object?> config) async {
        final mock = SuplaCloudRestClient(
          account,
          httpClient: MockClient(
            (_) async => http.Response(
              jsonEncode([
                {
                  'id': 1,
                  'functionId': 422,
                  'caption': 'T',
                  'state': {'connected': true},
                  'config': config,
                },
              ]),
              200,
            ),
          ),
        );
        return (await mock.listChannels()).single;
      }

      Map<String, Object?> schedule({Object? quarters, Object? programs}) => {
        'weeklySchedule': {
          'quarters': quarters ?? List.filled(672, 1),
          'programSettings':
              programs ??
              {
                '1': {
                  'mode': 'HEAT',
                  'setpointTemperatureHeat': 21,
                  'setpointTemperatureCool': null,
                },
              },
        },
      };

      test('a valid schedule parses', () async {
        final s = (await load(schedule())).schedule!;
        expect(s.quarters, hasLength(672));
        expect(s.programs, {
          1: const Program(mode: ThermostatMode.heat, heat: 21),
        });
      });

      final bad = <String, Map<String, Object?>>{
        'missing key': {},
        'non-map': {'weeklySchedule': 5},
        '671 quarters': schedule(quarters: List.filled(671, 1)),
        'quarter naming no program': schedule(
          quarters: [3, ...List.filled(671, 1)],
        ),
        'non-integer quarter': schedule(
          quarters: ['a', ...List.filled(671, 1)],
        ),
        'key x': schedule(
          programs: {
            'x': {'mode': 'HEAT'},
          },
        ),
        'mode DRY': schedule(
          programs: {
            '1': {'mode': 'DRY'},
          },
        ),
      };
      for (final e in bad.entries) {
        test('${e.key} gives a null schedule', () async {
          expect((await load(e.value)).schedule, isNull);
        });
      }

      test('heatCoolOffsetMin is read as a number', () async {
        expect(
          (await load({
            'temperatureConstraints': {'heatCoolOffsetMin': 2},
          })).heatCoolOffset,
          2.0,
        );
      });

      test('a missing or string heatCoolOffsetMin gives null', () async {
        expect((await load({})).heatCoolOffset, isNull);
        expect(
          (await load({
            'temperatureConstraints': {'heatCoolOffsetMin': '2'},
          })).heatCoolOffset,
          isNull,
        );
      });
    });

    test('Open, Close and OpenClose send their names only', () async {
      final bodies = <Object?>[];
      final mock = SuplaCloudRestClient(
        account,
        httpClient: MockClient((r) async {
          bodies.add(jsonDecode(r.body));
          return http.Response('', 202);
        }),
      );
      await mock.execute(1, const Open());
      await mock.execute(1, const Close());
      await mock.execute(1, const OpenClose());
      expect(bodies, [
        {'action': 'OPEN'},
        {'action': 'CLOSE'},
        {'action': 'OPEN_CLOSE'},
      ]);
    });

    test('thermostat mode and heat/cool actions send their bodies', () async {
      final bodies = <Object?>[];
      final mock = SuplaCloudRestClient(
        account,
        httpClient: MockClient((r) async {
          bodies.add(jsonDecode(r.body));
          return http.Response('', 202);
        }),
      );
      await mock.execute(1, const SwitchToProgram());
      await mock.execute(1, const SwitchToManual());
      await mock.execute(1, SetTemperatures(heat: 20, cool: 24));
      await mock.execute(1, SetTemperatures(cool: 24));
      expect(bodies, [
        {'action': 'SWITCH_TO_PROGRAM_MODE'},
        {'action': 'SWITCH_TO_MANUAL_MODE'},
        {
          'action': 'HVAC_SET_TEMPERATURES',
          'temperatureHeat': 20.0,
          'temperatureCool': 24.0,
        },
        {'action': 'HVAC_SET_TEMPERATURES', 'temperatureCool': 24.0},
      ]);
    });

    test(
      'ShutPartially sends SHUT_PARTIALLY with the given values only',
      () async {
        final bodies = <Object?>[];
        final mock = SuplaCloudRestClient(
          account,
          httpClient: MockClient((r) async {
            bodies.add(jsonDecode(r.body));
            return http.Response('', 202);
          }),
        );
        await mock.execute(1, ShutPartially(percent: 40));
        await mock.execute(1, ShutPartially(percent: 40, tilt: 20));
        await mock.execute(1, ShutPartially(tilt: 20));
        expect(bodies, [
          {'action': 'SHUT_PARTIALLY', 'percentage': 40},
          {'action': 'SHUT_PARTIALLY', 'percentage': 40, 'tilt': 20},
          {'action': 'SHUT_PARTIALLY', 'tilt': 20},
        ]);
      },
    );

    test(
      'SetLight sends SET_RGBW_PARAMETERS with the given values only',
      () async {
        final bodies = <Object?>[];
        final mock = SuplaCloudRestClient(
          account,
          httpClient: MockClient((r) async {
            bodies.add(jsonDecode(r.body));
            return http.Response('', 202);
          }),
        );
        await mock.execute(1, SetLight(brightness: 40));
        await mock.execute(1, SetLight(whiteTemperature: 30));
        await mock.execute(1, SetLight(hue: 120, colorBrightness: 80));
        expect(bodies, [
          {'action': 'SET_RGBW_PARAMETERS', 'brightness': 40},
          {'action': 'SET_RGBW_PARAMETERS', 'white_temperature': 30},
          {'action': 'SET_RGBW_PARAMETERS', 'hue': 120, 'color_brightness': 80},
        ]);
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

  group('open-close functions against the fake', () {
    Future<List<Channel>> all(ChannelFunction f) async =>
        (await client.listChannels()).where((c) => c.function == f).toList();

    test('gates, garage door and locks parse with their actions', () async {
      final gates = await all(ChannelFunction.gate);
      final withSensor = gates.firstWhere(
        (c) => (c.state as BinaryState).hi != null,
      );
      final without = gates.firstWhere(
        (c) => (c.state as BinaryState).hi == null,
      );
      const three = {ActionKind.open, ActionKind.close, ActionKind.openClose};
      expect(withSensor.actions, three);
      expect(without.actions, three);
      final garage = (await all(ChannelFunction.garageDoor)).single;
      expect((garage.state as BinaryState).hi, isFalse);
      expect(garage.actions, three);
      for (final f in [ChannelFunction.gatewayLock, ChannelFunction.doorLock]) {
        final lock = (await all(f)).single;
        expect(lock.state, isA<BinaryState>());
        expect((lock.state as BinaryState).hi, isNull);
        expect(lock.actions, {ActionKind.open});
      }
    });

    test('the valves carry their flags and the 950 its position', () async {
      final valves = (await all(ChannelFunction.valve))
          .map((c) => c.state as ValveState)
          .toList();
      final flooded = valves.firstWhere((v) => v.flooding == true);
      expect(flooded.closed, isTrue);
      expect(flooded.canOpen, isFalse);
      final normal = valves.firstWhere((v) => v.flooding == false);
      expect((normal.manuallyClosed, normal.motorProblem), (false, false));
      expect(normal.canOpen, isTrue);
      final valve = (await all(ChannelFunction.valve)).first;
      expect(valve.actions, {ActionKind.open, ActionKind.close});
      final roller = (await all(ChannelFunction.rollerGarageDoor)).single;
      expect((roller.state as ShutterState).shutPercent, 100);
      expect(
        roller.actions,
        containsAll([ActionKind.reveal, ActionKind.shut, ActionKind.stop]),
      );
    });

    test('OPEN on the flooded valve is ActionRejected', () async {
      final valves = await all(ChannelFunction.valve);
      final flooded = valves.firstWhere(
        (c) => (c.state as ValveState).flooding == true,
      );
      expect(
        client.execute(flooded.id, const Open()),
        throwsA(isA<ActionRejected>()),
      );
      final normal = valves.firstWhere(
        (c) => (c.state as ValveState).flooding == false,
      );
      await client.execute(normal.id, const Close());
      await client.execute(normal.id, const Open());
    });
  });

  group('writes', () {
    final sourceJson = {
      'quarters': List.filled(672, 1),
      'extra': {'k': 1},
      'programSettings': {
        '1': {
          'mode': 'HEAT',
          'setpointTemperatureHeat': 21,
          'setpointTemperatureCool': null,
          'unknown': 'x',
        },
      },
    };

    (SuplaCloudRestClient, List<http.Request>) mock(
      int status, {
      Object? reply,
    }) {
      final seen = <http.Request>[];
      final c = SuplaCloudRestClient(
        account,
        httpClient: MockClient((r) async {
          seen.add(r);
          if (reply is Exception) throw reply;
          return http.Response('', status);
        }),
      );
      return (c, seen);
    }

    Future<WeeklySchedule> loaded() async {
      final c = SuplaCloudRestClient(
        account,
        httpClient: MockClient(
          (_) async => http.Response(
            jsonEncode([
              {
                'id': 1,
                'functionId': 422,
                'caption': 'T',
                'state': {'connected': true},
                'config': {'weeklySchedule': sourceJson},
              },
            ]),
            200,
          ),
        ),
      );
      return (await c.listChannels()).single.schedule!;
    }

    test('rename sends PUT with only the caption', () async {
      final (c, seen) = mock(200);
      await c.rename(7, 'Hall');
      expect(seen.single.method, 'PUT');
      expect(seen.single.url.path, endsWith('/api/3/channels/7'));
      expect(seen.single.body, '{"caption":"Hall"}');
    });

    test('a parsed schedule keeps the decoded map as source', () async {
      expect((await loaded()).source, sourceJson);
    });

    test('saveSchedule sends the edit and the loaded schedule', () async {
      final s = await loaded();
      final quarters = [...s.quarters]..[3] = 0;
      final edited = s.copyWith(
        quarters: quarters,
        programs: {1: const Program(mode: ThermostatMode.heat, heat: 22.5)},
      );
      final (c, seen) = mock(200);
      await c.saveSchedule(7, edited);
      final body = jsonDecode(seen.single.body) as Map<String, dynamic>;
      expect(body.keys, {'config', 'configBefore'});
      expect(body['configBefore'], {'weeklySchedule': sourceJson});
      expect(body['config'], {
        'weeklySchedule': {
          ...sourceJson,
          'quarters': quarters,
          'programSettings': {
            '1': {
              'mode': 'HEAT',
              'setpointTemperatureHeat': 22.5,
              'setpointTemperatureCool': null,
              'unknown': 'x',
            },
          },
        },
      });
    });

    test('an unedited integer setpoint stays an integer', () async {
      final s = await loaded();
      final (c, seen) = mock(200);
      await c.saveSchedule(7, s.copyWith());
      expect(seen.single.body, contains('"setpointTemperatureHeat":21,'));
      expect(seen.single.body, isNot(contains('21.0')));
    });

    test('saveSchedule without a source throws StateError', () async {
      final (c, _) = mock(200);
      expect(
        c.saveSchedule(
          7,
          WeeklySchedule(quarters: List.filled(672, 0), programs: const {}),
        ),
        throwsStateError,
      );
    });

    for (final (status, matcher) in <(int, Matcher)>[
      (204, completes),
      (400, throwsA(isA<ActionRejected>())),
      (422, throwsA(isA<ActionRejected>())),
      (401, throwsA(isA<Unauthorized>())),
      (403, throwsA(isA<Unauthorized>())),
      (409, throwsA(isA<Conflict>())),
      (500, throwsA(isA<ServerError>())),
    ]) {
      test('PUT answered $status', () async {
        final (c, _) = mock(status);
        await expectLater(c.rename(7, 'Hall'), matcher);
      });
    }

    test('a rejected PUT carries the fixed message', () async {
      final (c, _) = mock(422);
      await expectLater(
        c.rename(7, 'Hall'),
        throwsA(
          isA<ActionRejected>().having(
            (e) => e.message,
            'message',
            'The cloud rejected the change.',
          ),
        ),
      );
    });

    test('a PUT timeout is NotReachable', () async {
      final (c, _) = mock(200, reply: TimeoutException('t'));
      await expectLater(c.rename(7, 'Hall'), throwsA(isA<NotReachable>()));
    });

    test('a PATCH answered 409 is still ActionRejected', () async {
      final (c, _) = mock(409);
      await expectLater(
        c.execute(7, const TurnOn()),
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

  group('userIcons', () {
    final account = CloudAccount(
      baseUrl: Uri.parse('https://cloud.example'),
      token: _token,
    );

    Uint8List png({int width = 21, int height = 16, int extra = 0}) {
      final b = ByteData(24 + extra);
      const sig = [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a];
      for (var i = 0; i < 8; i++) {
        b.setUint8(i, sig[i]);
      }
      b.setUint32(8, 13);
      for (var i = 0; i < 4; i++) {
        b.setUint8(12 + i, 'IHDR'.codeUnitAt(i));
      }
      b.setUint32(16, width);
      b.setUint32(20, height);
      return b.buffer.asUint8List();
    }

    String b64(Uint8List b) => base64Encode(b);

    Map<String, Object?> icon(int id, List<Object?> images) => {
      'id': id,
      'functionId': 130,
      'images': images,
    };

    SuplaCloudRestClient answering(Object? body, {List<Uri>? seen}) =>
        SuplaCloudRestClient(
          account,
          httpClient: MockClient((r) async {
            seen?.add(r.url);
            return http.Response(jsonEncode(body), 200);
          }),
        );

    Future<Map<int, UserIcon>> load(List<Object?> images) async =>
        await answering([icon(1, images)]).userIcons({1});

    test('returns icon 1 of the fake cloud with its images', () async {
      final icons = await client.userIcons({1});
      expect(icons.keys, [1]);
      expect(icons[1]!.images, hasLength(2));
      expect(icons[1]!.images.first.sublist(1, 4), 'PNG'.codeUnits);
    });

    test('an empty id set sends no request', () async {
      final seen = <Uri>[];
      expect(await answering([], seen: seen).userIcons({}), isEmpty);
      expect(seen, isEmpty);
    });

    test('more than 50 ids are split into several requests', () async {
      final seen = <Uri>[];
      await answering(
        [],
        seen: seen,
      ).userIcons({for (var i = 1; i <= 120; i++) i});
      expect(seen, hasLength(3));
      final sizes = [
        for (final u in seen) u.queryParameters['ids']!.split(',').length,
      ];
      expect(sizes, [50, 50, 20]);
      expect(seen.first.queryParameters['include'], 'images');
    });

    test('one failed request fails the call, with no partial result', () {
      var n = 0;
      final failing = SuplaCloudRestClient(
        account,
        httpClient: MockClient((_) async {
          n++;
          if (n == 2) return http.Response('', 503);
          return http.Response(
            jsonEncode([
              icon(1, [b64(png())]),
            ]),
            200,
          );
        }),
      );
      expect(
        failing.userIcons({for (var i = 1; i <= 60; i++) i}),
        throwsA(isA<ServerError>()),
      );
    });

    test('a body that is not a list is ServerError', () {
      expect(answering({'id': 1}).userIcons({1}), throwsA(isA<ServerError>()));
    });

    test('an icon with 4 images is kept, with 5 dropped', () async {
      final one = b64(png());
      expect(await load([one, one, one, one]), hasLength(1));
      expect(await load([one, one, one, one, one]), isEmpty);
    });

    test('an icon without images is dropped', () async {
      expect(await load([]), isEmpty);
    });

    test('an image over 256 KiB is dropped', () async {
      expect(await load([b64(png(extra: 256 * 1024 - 23))]), isEmpty);
      expect(await load([b64(png(extra: 256 * 1024 - 24))]), hasLength(1));
    });

    test('a non-PNG is dropped', () async {
      expect(
        await load([b64(Uint8List.fromList(List.filled(30, 7)))]),
        isEmpty,
      );
    });

    test('an IHDR over 1024 x 1024 is dropped', () async {
      expect(await load([b64(png(width: 1025))]), isEmpty);
      expect(await load([b64(png(height: 1025))]), isEmpty);
      expect(await load([b64(png(width: 1024, height: 1024))]), hasLength(1));
    });

    test('bad base64 or a non-string image is dropped', () async {
      expect(await load(['not base64!!']), isEmpty);
      expect(await load([42]), isEmpty);
    });

    test('an invalid icon does not drop the valid ones', () async {
      final icons = await answering([
        icon(1, ['!']),
        icon(2, [b64(png())]),
      ]).userIcons({1, 2});
      expect(icons.keys, [2]);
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

    group('state kinds', () {
      Future<ChannelState> parsed(ChannelFunction f, String state) async =>
          (await answering(
            200,
            '{"states":[{"id":1,"state":$state}],"devices":[]}',
          ).channelStates({1: f}))[1]!.state;

      Future<ChannelState> listed(
        ChannelFunction f,
        String state,
      ) async => (await answering(
        200,
        '[{"id":1,"functionId":${f.id},"state":$state,"location":{"id":1}}]',
      ).listChannels()).single.state;

      test('missing keys give null fields', () async {
        expect(
          await parsed(ChannelFunction.depthSensor, '{}'),
          const ScalarState(),
        );
        expect(
          await parsed(ChannelFunction.doorSensor, '{}'),
          const BinaryState(),
        );
        expect(
          await parsed(ChannelFunction.waterTank, '{}'),
          const TankState(),
        );
        expect(
          await parsed(ChannelFunction.electricityMeter, '{}'),
          const ElectricityMeterState(),
        );
        expect(
          await parsed(ChannelFunction.icGasMeter, '{}'),
          const ImpulseCounterState(),
        );
      });

      test('a valve parses its four flags; missing keys give null', () async {
        expect(
          await parsed(
            ChannelFunction.valve,
            '{"closed":true,"manuallyClosed":false,"flooding":false,'
            '"motorProblem":true}',
          ),
          const ValveState(
            closed: true,
            manuallyClosed: false,
            flooding: false,
            motorProblem: true,
          ),
        );
        expect(await parsed(ChannelFunction.valve, '{}'), const ValveState());
      });

      test('a wrongly typed valve flag is ServerError', () {
        expect(
          parsed(ChannelFunction.valve, '{"closed":"yes"}'),
          throwsA(isA<ServerError>()),
        );
        expect(
          parsed(ChannelFunction.valve, '{"flooding":1}'),
          throwsA(isA<ServerError>()),
        );
      });

      test('gates and locks read hi and ignore partial_hi', () async {
        expect(
          await parsed(ChannelFunction.gate, '{"hi":true,"partial_hi":false}'),
          const BinaryState(hi: true),
        );
        expect(
          await parsed(ChannelFunction.doorLock, '{}'),
          const BinaryState(hi: null),
        );
        expect(
          await parsed(ChannelFunction.garageDoor, '{"partial_hi":true}'),
          const BinaryState(),
        );
      });

      test('a roller garage door parses as a shutter without tilt', () async {
        expect(
          await parsed(
            ChannelFunction.rollerGarageDoor,
            '{"shut":100,"tiltPercent":20}',
          ),
          const ShutterState(shutPercent: 100),
        );
      });

      test('wrong type of the own kind is ServerError', () {
        expect(
          parsed(ChannelFunction.doorSensor, '{"hi":1}'),
          throwsA(isA<ServerError>()),
        );
        expect(
          parsed(ChannelFunction.waterTank, '{"fillLevel":"a"}'),
          throwsA(isA<ServerError>()),
        );
        expect(
          parsed(ChannelFunction.windSensor, '{"value":"a"}'),
          throwsA(isA<ServerError>()),
        );
        expect(
          parsed(ChannelFunction.icGasMeter, '{"currency":1}'),
          throwsA(isA<ServerError>()),
        );
        expect(
          parsed(ChannelFunction.electricityMeter, '{"phases":{}}'),
          throwsA(isA<ServerError>()),
        );
        expect(
          listed(ChannelFunction.powerSwitch, '[]'),
          throwsA(isA<ServerError>()),
        );
        expect(
          listed(ChannelFunction.powerSwitch, '"on"'),
          throwsA(isA<ServerError>()),
        );
      });

      test('shutter reads shut, tilt and notCalibrated', () async {
        expect(
          await parsed(ChannelFunction.rollerShutter, '{"shut":40}'),
          const ShutterState(shutPercent: 40),
        );
        expect(
          await parsed(
            ChannelFunction.facadeBlind,
            '{"shut":40,"tiltPercent":20}',
          ),
          const ShutterState(shutPercent: 40, tiltPercent: 20),
        );
        expect(
          await parsed(
            ChannelFunction.rollerShutter,
            '{"shut":40,"tiltPercent":20}',
          ),
          const ShutterState(shutPercent: 40),
        );
        expect(
          await parsed(
            ChannelFunction.rollerShutter,
            '{"shut":0,"notCalibrated":true}',
          ),
          const ShutterState(notCalibrated: true),
        );
        expect(
          await parsed(
            ChannelFunction.facadeBlind,
            '{"shut":150,"tiltPercent":-5}',
          ),
          const ShutterState(),
        );
        expect(
          await parsed(ChannelFunction.facadeBlind, '{}'),
          const ShutterState(),
        );
      });

      test('a fractional shut is truncated', () async {
        expect(
          await parsed(ChannelFunction.rollerShutter, '{"shut":40.5}'),
          const ShutterState(shutPercent: 40),
        );
      });

      test('shutter wrong types are ServerError', () {
        expect(
          parsed(ChannelFunction.rollerShutter, '{"shut":"a"}'),
          throwsA(isA<ServerError>()),
        );
        expect(
          parsed(ChannelFunction.facadeBlind, '{"tiltPercent":"a"}'),
          throwsA(isA<ServerError>()),
        );
        expect(
          parsed(ChannelFunction.rollerShutter, '{"notCalibrated":1}'),
          throwsA(isA<ServerError>()),
        );
      });

      test('wrong type of another kind is ignored', () async {
        expect(
          await parsed(ChannelFunction.doorSensor, '{"hi":true,"on":3}'),
          const BinaryState(hi: true),
        );
        expect(
          await parsed(ChannelFunction.unsupported, '{"on":"x","shut":"y"}'),
          const UnsupportedState(),
        );
      });

      test('measured values fall back to the plain keys', () async {
        expect(
          await parsed(
            ChannelFunction.humidityAndTemperature,
            '{"temperatureMain":20.5,"humidityMain":40}',
          ),
          const ClimateState(temperature: 20.5, humidity: 40),
        );
        expect(
          await parsed(
            ChannelFunction.humidityAndTemperature,
            '{"temperature":21,"humidity":41}',
          ),
          const ClimateState(temperature: 21, humidity: 41),
        );
        expect(
          await parsed(ChannelFunction.thermostat, '{"temperature":19}'),
          const ThermostatState(temperature: 19),
        );
      });

      test('a thermostat reads mode, schedule flag and override', () async {
        expect(
          await parsed(
            ChannelFunction.thermostat,
            '{"mode":"HEAT","manual":false,'
            '"weeklyScheduleTemporalOverride":true,"temperatureHeat":21}',
          ),
          const ThermostatState(
            mode: ThermostatMode.heat,
            scheduleRunning: true,
            temporaryChange: true,
            targetTemperature: 21,
          ),
        );
      });

      test('thermostat mode strings, unknown and missing keys', () async {
        for (final (name, mode) in [
          ('OFF', ThermostatMode.off),
          ('HEAT', ThermostatMode.heat),
          ('COOL', ThermostatMode.cool),
          ('HEAT_COOL', ThermostatMode.heatCool),
          ('NOT_SET', ThermostatMode.notSet),
        ]) {
          expect(
            (await parsed(ChannelFunction.thermostat, '{"mode":"$name"}')),
            ThermostatState(mode: mode),
            reason: name,
          );
        }
        expect(
          await parsed(ChannelFunction.thermostat, '{"mode":"FAN_ONLY"}'),
          const ThermostatState(),
        );
        final s = await parsed(
          ChannelFunction.thermostat,
          '{"mode":"HEAT"}',
        ) as ThermostatState;
        expect(s.scheduleRunning, isNull);
        expect(s.temporaryChange, isFalse);
        expect(
          (await parsed(
            ChannelFunction.thermostat,
            '{"manual":true}',
          ) as ThermostatState).scheduleRunning,
          isFalse,
        );
      });

      test('a 422 reads the cool target; a 420 does not', () async {
        expect(
          await parsed(
            ChannelFunction.thermostatHeatCool,
            '{"mode":"HEAT_COOL","temperatureHeat":20,"temperatureCool":24}',
          ),
          const ThermostatState(
            mode: ThermostatMode.heatCool,
            targetTemperature: 20,
            targetCool: 24,
          ),
        );
        expect(
          await parsed(
            ChannelFunction.thermostat,
            '{"temperatureHeat":20,"temperatureCool":24}',
          ),
          const ThermostatState(targetTemperature: 20),
        );
        expect(
          await parsed(
            ChannelFunction.thermostatHeatCool,
            '{"temperatureCool":null}',
          ),
          const ThermostatState(),
        );
      });

      test('thermostat heating and cooling flags', () async {
        for (final f in [
          ChannelFunction.thermostat,
          ChannelFunction.thermostatHeatCool,
        ]) {
          expect(
            await parsed(f, '{"heating":true,"cooling":false}'),
            isA<ThermostatState>()
                .having((s) => s.heating, 'heating', isTrue)
                .having((s) => s.cooling, 'cooling', isFalse),
          );
          expect(
            await parsed(f, '{"heating":false,"cooling":true}'),
            isA<ThermostatState>()
                .having((s) => s.heating, 'heating', isFalse)
                .having((s) => s.cooling, 'cooling', isTrue),
          );
          for (final body in ['{}', '{"heating":null,"cooling":null}']) {
            expect(
              await parsed(f, body),
              isA<ThermostatState>()
                  .having((s) => s.heating, 'heating', isNull)
                  .having((s) => s.cooling, 'cooling', isNull),
              reason: body,
            );
          }
        }
        expect(
          await parsed(ChannelFunction.thermostat, '{"connected":false}'),
          isA<ThermostatState>()
              .having((s) => s.heating, 'heating', isNull)
              .having((s) => s.cooling, 'cooling', isNull),
        );
      });

      test('thermostat wrong types are ServerError', () {
        for (final body in [
          '{"mode":1}',
          '{"manual":"yes"}',
          '{"weeklyScheduleTemporalOverride":"yes"}',
          '{"heating":"true"}',
          '{"heating":1}',
          '{"cooling":"true"}',
          '{"cooling":1}',
          '{"temperatureMain":"a"}',
        ]) {
          expect(
            parsed(ChannelFunction.thermostatHeatCool, body),
            throwsA(isA<ServerError>()),
            reason: body,
          );
        }
        expect(
          parsed(ChannelFunction.thermostatHeatCool, '{"temperatureCool":"a"}'),
          throwsA(isA<ServerError>()),
        );
      });

      test('no-reading temperature and humidity are null', () async {
        expect(
          await parsed(
            ChannelFunction.humidityAndTemperature,
            '{"temperature":-273,"humidity":-1}',
          ),
          const ClimateState(),
        );
        expect(
          await parsed(ChannelFunction.thermostat, '{"temperatureMain":-275}'),
          const ThermostatState(),
        );
        expect(
          await parsed(ChannelFunction.humidity, '{"humidity":0}'),
          const ClimateState(humidity: 0),
        );
      });

      test('battery is an int 0-100, anything else is null', () async {
        Future<int?> battery(String extended) async => (await parsed(
          ChannelFunction.powerSwitch,
          '{"extendedState":$extended}',
        )).batteryLevel;
        expect(await battery('{"batteryLevel":55}'), 55);
        expect(await battery('{"batteryLevel":0}'), 0);
        expect(await battery('{"batteryLevel":100}'), 100);
        expect(await battery('{"batteryLevel":101}'), isNull);
        expect(await battery('{"batteryLevel":-1}'), isNull);
        expect(await battery('{"batteryLevel":50.5}'), isNull);
        expect(await battery('{"batteryLevel":"5"}'), isNull);
        expect(await battery('"x"'), isNull);
        expect(await battery('null'), isNull);
      });

      test('signal is Wi-Fi, else bridge, an int 0-100 or null', () async {
        Future<void> expectSignal(String extended, int? signal) async {
          final state = '{"extendedState":$extended}';
          for (final read in [listed, parsed]) {
            expect(
              (await read(ChannelFunction.powerSwitch, state)).signalStrength,
              signal,
              reason: extended,
            );
          }
        }

        String both(String wifi, String bridge) =>
            '{"wifiSignalStrength":$wifi,"bridgeNodeSignalStrength":$bridge}';

        await expectSignal(both('70', '20'), 70);
        await expectSignal('{"bridgeNodeSignalStrength":20}', 20);
        for (final value in [0, 100]) {
          await expectSignal('{"wifiSignalStrength":$value}', value);
          await expectSignal('{"bridgeNodeSignalStrength":$value}', value);
          await expectSignal(both('$value', '20'), value);
        }
        for (final bad in ['-1', '101', '"50"', '50.5', 'null']) {
          await expectSignal(both(bad, '20'), 20);
          await expectSignal('{"wifiSignalStrength":$bad}', null);
          await expectSignal('{"bridgeNodeSignalStrength":$bad}', null);
        }
        await expectSignal('{}', null);
        await expectSignal('"x"', null);
        await expectSignal('[1]', null);
        await expectSignal('null', null);
      });

      test('scalar reads depth for 210 and distance for 220', () async {
        expect(
          await parsed(
            ChannelFunction.depthSensor,
            '{"depth":1.5,"distance":9,"value":8}',
          ),
          const ScalarState(value: 1.5),
        );
        expect(
          await parsed(
            ChannelFunction.distanceSensor,
            '{"depth":1.5,"distance":9,"value":8}',
          ),
          const ScalarState(value: 9),
        );
        expect(
          await parsed(ChannelFunction.windSensor, '{"value":8}'),
          const ScalarState(value: 8),
        );
      });

      test('tank and binary values are read', () async {
        expect(
          await parsed(
            ChannelFunction.container,
            '{"fillLevel":15,"warningLevel":true,"alarmLevel":false,'
            '"invalidSensorState":false}',
          ),
          const TankState(
            fillLevel: 15,
            warning: true,
            alarm: false,
            invalidSensor: false,
          ),
        );
        expect(
          await listed(ChannelFunction.floodSensor, '{"hi":false}'),
          const BinaryState(hi: false),
        );
      });

      group('lights', () {
        test('a 205 state gives all five values', () async {
          expect(
            await parsed(
              ChannelFunction.dimmerCctAndRgb,
              '{"on":true,"brightness":60,"white_temperature":50,'
              '"hue":120,"color_brightness":80}',
            ),
            const LightState(
              on: true,
              brightness: 60,
              whiteTemperature: 50,
              hue: 120,
              colorBrightness: 80,
            ),
          );
        });

        test('keys of parts the function lacks are not read', () async {
          expect(
            await parsed(
              ChannelFunction.dimmer,
              '{"on":true,"brightness":60,"hue":"x","white_temperature":"x",'
              '"color_brightness":"x"}',
            ),
            const LightState(on: true, brightness: 60),
          );
          expect(
            await listed(
              ChannelFunction.rgbLighting,
              '{"on":true,"hue":10,"color_brightness":20,"brightness":"x"}',
            ),
            const LightState(on: true, hue: 10, colorBrightness: 20),
          );
        });

        test('numbers are truncated, bad ranges become null', () async {
          expect(
            await parsed(ChannelFunction.dimmer, '{"brightness":60.0}'),
            const LightState(brightness: 60),
          );
          expect(
            await parsed(ChannelFunction.dimmer, '{"brightness":101}'),
            const LightState(),
          );
          expect(
            await parsed(
              ChannelFunction.dimmerAndRgb,
              '{"hue":360,"color_brightness":-1}',
            ),
            const LightState(),
          );
        });

        test('wrong types are ServerError', () {
          expect(
            parsed(ChannelFunction.dimmer, '{"brightness":"60"}'),
            throwsA(isA<ServerError>()),
          );
          expect(
            parsed(ChannelFunction.rgbLighting, '{"hue":"1"}'),
            throwsA(isA<ServerError>()),
          );
          expect(
            parsed(ChannelFunction.dimmer, '{"on":"yes"}'),
            throwsA(isA<ServerError>()),
          );
        });

        test('a staircase timer is a switch', () async {
          expect(
            await parsed(ChannelFunction.staircaseTimer, '{"on":true}'),
            const SwitchState(on: true),
          );
        });
      });

      test('meter phases drop all-zero ones', () async {
        const phases =
            '[{"number":1,"voltage":230,"current":0,"powerActive":0,'
            '"totalForwardActiveEnergy":12.5},'
            '{"number":2,"voltage":0,"current":0,"powerActive":0,'
            '"totalForwardActiveEnergy":0},'
            '{"number":3,"voltage":0,"current":0,"powerActive":5,'
            '"totalForwardActiveEnergy":0}]';
        final state = await parsed(
          ChannelFunction.electricityMeter,
          '{"support":0,"phases":$phases}',
        ) as ElectricityMeterState;
        expect(state.phases.map((p) => p.number), [1, 3]);
        expect(state.phases.last.powerActive, 5);
      });

      test('POWER_ACTIVE_KW multiplies powerActive by 1000', () async {
        const phases =
            '[{"number":1,"voltage":230,"current":1,"powerActive":1.5,'
            '"totalForwardActiveEnergy":2}]';
        final state = await parsed(
          ChannelFunction.electricityMeter,
          '{"support":${0x100000 | 0x10},"phases":$phases}',
        ) as ElectricityMeterState;
        expect(state.phases.single.powerActive, 1500);
        expect(state.phases.single.totalForwardActiveEnergy, 2);
      });

      test('empty or null currency means no price', () async {
        for (final c in ['""', 'null']) {
          final state = await parsed(
            ChannelFunction.electricityMeter,
            '{"currency":$c,"totalCost":0,"pricePerUnit":0}',
          ) as ElectricityMeterState;
          expect(state.currency, isNull);
        }
        final counter = await parsed(
          ChannelFunction.icWaterMeter,
          '{"currency":"PLN","pricePerUnit":0.5,"totalCost":5}',
        ) as ImpulseCounterState;
        expect(counter.currency, 'PLN');
        expect(counter.pricePerUnit, 0.5);
      });

      test('impulse counter unit null stays null', () async {
        final state = await parsed(
          ChannelFunction.icGasMeter,
          '{"unit":null,"calculatedValue":3,"counter":7}',
        ) as ImpulseCounterState;
        expect(state.unit, isNull);
        expect(state.calculatedValue, 3);
        expect(state.counter, 7);
      });
    });

    group('state kinds from the fixtures', () {
      test('every kind is parsed, found by function', () async {
        final channels = await client.listChannels();
        T of<T extends ChannelState>(ChannelFunction f) =>
            channels.firstWhere((c) => c.function == f).state as T;
        expect(of<ScalarState>(ChannelFunction.depthSensor).value, 1.5);
        expect(of<ScalarState>(ChannelFunction.windSensor).value, 3.5);
        expect(of<BinaryState>(ChannelFunction.binarySensor).hi, isTrue);
        final tank = of<TankState>(ChannelFunction.container);
        expect((tank.fillLevel, tank.warning), (15, true));
        final meter = of<ElectricityMeterState>(
          ChannelFunction.electricityMeter,
        );
        expect(meter.phases.map((p) => p.number), [1]);
        expect(meter.currency, isNull);
        final gas = of<ImpulseCounterState>(ChannelFunction.icGasMeter);
        expect((gas.unit, gas.currency, gas.counter), ('m\u00b3', 'PLN', 1000));
      });

      test('channelStates parses the same kinds', () async {
        final channels = await client.listChannels();
        final states = await client.channelStates({
          for (final c in channels) c.id: c.function,
        });
        for (final c in channels) {
          expect(states[c.id]!.state.runtimeType, c.state.runtimeType);
        }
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

  group('measurementLogs', () {
    test('parses the fake cloud rows of every loggable function', () async {
      final loggable = (await client.listChannels()).where(
        (c) => c.function.historyKind != null,
      );
      expect(loggable, isNotEmpty);
      for (final c in loggable) {
        final samples = await client.measurementLogs(
          c.id,
          c.function,
          afterTimestamp: 0,
        );
        expect(samples, isNotEmpty, reason: '${c.function}');
        for (final s in samples) {
          expect(
            s.temperature ?? s.humidity ?? s.total,
            isNotNull,
            reason: '${c.function}',
          );
        }
      }
    });

    late List<http.Request> requests;

    SuplaCloudRestClient mocked(
      Object? body, {
      int status = 200,
      Duration? delay,
    }) {
      requests = [];
      return SuplaCloudRestClient(
        account,
        timeout: const Duration(milliseconds: 200),
        httpClient: MockClient((request) async {
          requests.add(request);
          if (delay != null) await Future<void>.delayed(delay);
          return http.Response(jsonEncode(body), status);
        }),
      );
    }

    Future<List<HistorySample>> logs(Object? body, ChannelFunction function) =>
        mocked(body).measurementLogs(7, function, afterTimestamp: 1000);

    test('sends one authorised request with the paging query', () async {
      await logs([], ChannelFunction.thermometer);
      expect(requests, hasLength(1));
      final r = requests.single;
      expect(r.method, 'GET');
      expect(r.url.path, '/api/3/channels/7/measurement-logs');
      expect(r.url.queryParameters, {
        'afterTimestamp': '1000',
        'order': 'ASC',
        'limit': '10000',
      });
      expect(r.headers['Authorization'], 'Bearer $_token');
    });

    test('reads temperature, humidity and both', () async {
      final rows = [
        {'date_timestamp': 10, 'temperature': 21.5, 'humidity': 40},
      ];
      expect(await logs(rows, ChannelFunction.thermometer), [
        const HistorySample(at: 10, temperature: 21.5),
      ]);
      expect(await logs(rows, ChannelFunction.humidity), [
        const HistorySample(at: 10, humidity: 40),
      ]);
      expect(await logs(rows, ChannelFunction.humidityAndTemperature), [
        const HistorySample(at: 10, temperature: 21.5, humidity: 40),
      ]);
    });

    test('no-reading values become null and empty rows are dropped', () async {
      final rows = [
        {'date_timestamp': 10, 'temperature': -273, 'humidity': 50},
        {'date_timestamp': 20, 'temperature': -273, 'humidity': -1},
        {'date_timestamp': 30, 'temperature': null, 'humidity': null},
      ];
      expect(await logs(rows, ChannelFunction.humidityAndTemperature), [
        const HistorySample(at: 10, humidity: 50),
      ]);
      expect(await logs(rows, ChannelFunction.thermometer), isEmpty);
    });

    test('electricity total sums the non-null phases over 100000', () async {
      final rows = [
        {
          'date_timestamp': 10,
          'phase1_fae': 100000,
          'phase2_fae': null,
          'phase3_fae': 50000,
        },
        {
          'date_timestamp': 20,
          'phase1_fae': null,
          'phase2_fae': null,
          'phase3_fae': null,
        },
      ];
      expect(await logs(rows, ChannelFunction.electricityMeter), [
        const HistorySample(at: 10, total: 1.5),
      ]);
    });

    test('impulse counter total is calculated_value', () async {
      final rows = [
        {'date_timestamp': 10, 'calculated_value': 12.25},
        {'date_timestamp': 20, 'calculated_value': null},
      ];
      expect(await logs(rows, ChannelFunction.icWaterMeter), [
        const HistorySample(at: 10, total: 12.25),
      ]);
    });

    test('a malformed body is a ServerError without body values', () async {
      const secret = 'secret-value-xyz';
      final bad = <Object?>[
        {'secret': secret},
        [secret],
        [
          {'date_timestamp': secret, 'temperature': 1},
        ],
        [
          {'temperature': 1},
        ],
        [
          {'date_timestamp': 1.5, 'temperature': 1},
        ],
        [
          {'date_timestamp': 1, 'temperature': secret},
        ],
      ];
      for (final body in bad) {
        try {
          await logs(body, ChannelFunction.thermometer);
          fail('expected ServerError for $body');
        } on ServerError catch (e) {
          expect(e.toString(), isNot(contains(secret)));
        }
      }
      expect(
        logs([
          {'date_timestamp': 1, 'phase1_fae': secret},
        ], ChannelFunction.electricityMeter),
        throwsA(isA<ServerError>()),
      );
      expect(
        logs([
          {'date_timestamp': 1, 'calculated_value': secret},
        ], ChannelFunction.icGasMeter),
        throwsA(isA<ServerError>()),
      );
    });

    test('maps 401, 500 and a timeout to domain errors', () {
      expect(
        mocked(
          [],
          status: 401,
        ).measurementLogs(7, ChannelFunction.thermometer, afterTimestamp: 0),
        throwsA(isA<Unauthorized>()),
      );
      expect(
        mocked(
          [],
          status: 500,
        ).measurementLogs(7, ChannelFunction.thermometer, afterTimestamp: 0),
        throwsA(isA<ServerError>()),
      );
      expect(
        mocked(
          [],
          delay: const Duration(milliseconds: 500),
        ).measurementLogs(7, ChannelFunction.thermometer, afterTimestamp: 0),
        throwsA(isA<NotReachable>()),
      );
    });

    test('a function without history is an ArgumentError, never sent', () {
      final c = mocked([]);
      expect(
        () => c.measurementLogs(
          7,
          ChannelFunction.powerSwitch,
          afterTimestamp: 0,
        ),
        throwsArgumentError,
      );
      expect(requests, isEmpty);
    });
  });

  group('writes against the fake cloud', () {
    Future<void> restart(List<String>? scopes) async {
      await cloud.close();
      cloud = await FakeSuplaCloud.start(token: _token, scopes: scopes);
      account = CloudAccount(baseUrl: Uri.parse(cloud.url), token: _token);
      client = SuplaCloudRestClient(account);
    }

    Future<Channel> thermostat() =>
        byFunction(ChannelFunction.thermostatHeatCool);

    // The schedule with program 1 heating to [heat].
    WeeklySchedule withHeat(WeeklySchedule s, double heat) => s.copyWith(
      programs: {
        ...s.programs,
        1: Program(mode: s.programs[1]!.mode, heat: heat),
      },
    );

    test('rename then listChannels shows the caption', () async {
      final id = (await thermostat()).id;
      await client.rename(id, 'Salon');
      expect((await thermostat()).caption, 'Salon');
    });

    test('load, edit, save, load shows the edit with a new source', () async {
      final loaded = await thermostat();
      await client.saveSchedule(loaded.id, withHeat(loaded.schedule!, 22));
      final again = (await thermostat()).schedule!;
      expect(again.programs[1]!.heat, 22);
      expect(again.source, isNot(loaded.schedule!.source));
    });

    test('a schedule changed meanwhile is a Conflict', () async {
      final loaded = await thermostat();
      cloud.setSchedule(loaded.id, {
        'quarters': List.filled(672, 2),
        'programSettings': {
          '2': {
            'mode': 'HEAT',
            'setpointTemperatureHeat': 18,
            'setpointTemperatureCool': null,
          },
        },
      });
      await expectLater(
        client.saveSchedule(loaded.id, withHeat(loaded.schedule!, 22)),
        throwsA(isA<Conflict>()),
      );
    });

    test('an invalid schedule is ActionRejected', () async {
      final loaded = await thermostat();
      await expectLater(
        client.saveSchedule(loaded.id, withHeat(loaded.schedule!, 40)),
        throwsA(isA<ActionRejected>()),
      );
    });

    test('scopes without channels_rw are Unauthorized', () async {
      await restart(['channels_r', 'channels_ea', 'locations_r']);
      final id = (await thermostat()).id;
      await expectLater(
        client.rename(id, 'Salon'),
        throwsA(isA<Unauthorized>()),
      );
    });
  });
}
