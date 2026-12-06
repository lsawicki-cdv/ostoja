import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';

void main() {
  late List<http.BaseRequest> seen;
  late List<String> bodies;

  SuplaCloudRestClient clientFor(
    Object reply, {
    int status = 200,
    Duration? timeout,
  }) {
    seen = [];
    bodies = [];
    return SuplaCloudRestClient(
      CloudAccount(baseUrl: Uri.parse('https://cloud.test'), token: 't'),
      timeout: timeout ?? const Duration(seconds: 10),
      httpClient: MockClient((request) async {
        seen.add(request);
        bodies.add(request.body);
        if (reply is Exception) throw reply;
        return http.Response(
          reply is String ? reply : jsonEncode(reply),
          status,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  }

  Map<String, Object?> scene({Object? id = 7, Map<String, Object?>? extra}) => {
    'id': id,
    'caption': 'Evening',
    'enabled': true,
    'hidden': false,
    'location': {'id': 1, 'caption': 'Home'},
    'possibleActions': [
      {'name': 'EXECUTE'},
      {'name': 'INTERRUPT'},
      {'name': 'INTERRUPT_AND_EXECUTE'},
    ],
    'state': {'executing': false},
    ...?extra,
  };

  group('scenes list', () {
    test('requests the path and maps a scene', () async {
      final c = clientFor([scene()]);
      final scenes = await c.scenes.listScenes();
      expect(seen.single.method, 'GET');
      expect(
        seen.single.url.toString(),
        'https://cloud.test/api/3/scenes?include=location,state',
      );
      final s = scenes.single;
      expect(s.id, 7);
      expect(s.location.id, 1);
      expect(s.enabled, isTrue);
      expect(s.actions, {SceneActionKind.execute, SceneActionKind.interrupt});
      expect(s.state, isA<SceneIdle>());
    });

    test('drops hidden scenes and bad entries', () async {
      final c = clientFor([
        scene(extra: {'hidden': true}),
        scene(id: 'x'),
        scene(id: null),
        scene(extra: {'location': null}),
        scene(id: 8),
      ]);
      expect((await c.scenes.listScenes()).map((s) => s.id), [8]);
    });

    test('location falls back to locationId', () async {
      final c = clientFor([
        scene(extra: {'location': null, 'locationId': 4}),
      ]);
      expect((await c.scenes.listScenes()).single.location.id, 4);
    });

    Future<Duration?> left(Object? ms) async {
      final c = clientFor([
        scene(
          extra: {
            'state': {'executing': true, 'millisecondsToEnd': ms},
          },
        ),
      ]);
      final state = (await c.scenes.listScenes()).single.state;
      return (state as SceneRunning).left;
    }

    test('maps the time left', () async {
      expect(await left(65000), const Duration(seconds: 65));
      expect(await left(0), isNull);
      expect(await left(null), isNull);
      expect(await left(-5), Duration.zero);
      expect(await left(999999999999), const Duration(hours: 24));
    });

    test('a body that is not a list is a ServerError', () async {
      await expectLater(
        clientFor({'a': 1}).scenes.listScenes(),
        throwsA(isA<ServerError>()),
      );
      await expectLater(
        clientFor('not json').scenes.listScenes(),
        throwsA(isA<ServerError>()),
      );
    });
  });

  group('scene actions', () {
    test('execute and interrupt send the exact body', () async {
      var c = clientFor('', status: 202);
      await c.scenes.execute(7);
      expect(seen.single.method, 'PATCH');
      expect(seen.single.url.path, '/api/3/scenes/7');
      expect(bodies.single, '{"action":"EXECUTE"}');
      c = clientFor('', status: 202);
      await c.scenes.interrupt(7);
      expect(bodies.single, '{"action":"INTERRUPT"}');
    });

    test('409 carries the scene text', () async {
      await expectLater(
        clientFor('', status: 409).scenes.execute(7),
        throwsA(
          isA<ActionRejected>().having(
            (e) => e.message,
            'message',
            'The scene is running or cannot run now.',
          ),
        ),
      );
    });

    test('other errors map as for channels', () async {
      await expectLater(
        clientFor('', status: 422).scenes.execute(7),
        throwsA(isA<ActionRejected>()),
      );
      for (final status in [401, 403]) {
        await expectLater(
          clientFor('', status: status).scenes.execute(7),
          throwsA(isA<Unauthorized>()),
        );
      }
      await expectLater(
        clientFor(TimeoutException('t')).scenes.execute(7),
        throwsA(isA<NotReachable>()),
      );
    });
  });

  Map<String, Object?> groupJson({
    Object? id = 3,
    int functionId = 140,
    Map<String, Object?>? extra,
  }) => {
    'id': id,
    'caption': 'Lights',
    'hidden': false,
    'functionId': functionId,
    'location': {'id': 1, 'caption': 'Home'},
    'possibleActions': [
      {'name': 'TURN_ON'},
      {'name': 'TURN_OFF'},
    ],
    'state': {
      '11': {'on': true, 'connected': true},
      '12': {'on': false},
      'x': {'on': true},
    },
    ...?extra,
  };

  group('groups list', () {
    test('requests the path and maps members', () async {
      final c = clientFor([groupJson()]);
      final g = (await c.groups.listGroups()).single;
      expect(
        seen.single.url.toString(),
        'https://cloud.test/api/3/channel-groups?include=location,state',
      );
      expect(g.id, 3);
      expect(g.function, ChannelFunction.fromId(140));
      expect(g.actions, {ActionKind.turnOn, ActionKind.turnOff});
      expect(g.members.map((m) => m.channelId), [11, 12]);
      expect(g.members[0].online, isTrue);
      expect(g.members[1].online, isFalse);
      expect((g.members[0].state as SwitchState).on, isTrue);
    });

    test('keeps an unknown function without actions', () async {
      final c = clientFor([groupJson(functionId: 99999)]);
      final g = (await c.groups.listGroups()).single;
      expect(g.function, ChannelFunction.unsupported);
      expect(g.actions, isEmpty);
    });

    test('no state gives no members; bad entries are dropped', () async {
      final c = clientFor([
        groupJson(extra: {'state': null}),
        groupJson(extra: {'hidden': true}),
        groupJson(id: 'x'),
        groupJson(extra: {'location': null}),
      ]);
      final groups = await c.groups.listGroups();
      expect(groups, hasLength(1));
      expect(groups.single.members, isEmpty);
    });

    test('a bad body is a ServerError', () async {
      await expectLater(
        clientFor({'a': 1}).groups.listGroups(),
        throwsA(isA<ServerError>()),
      );
      await expectLater(
        clientFor('nope').groups.listGroups(),
        throwsA(isA<ServerError>()),
      );
    });
  });

  group('group actions', () {
    test('sends the body a channel gets', () async {
      for (final (action, json) in <(ChannelAction, String)>[
        (const TurnOn(), '{"action":"TURN_ON"}'),
        (const Shut(), '{"action":"SHUT"}'),
        (const OpenClose(), '{"action":"OPEN_CLOSE"}'),
      ]) {
        final c = clientFor('', status: 202);
        await c.groups.execute(3, action);
        expect(seen.single.method, 'PATCH');
        expect(seen.single.url.path, '/api/3/channel-groups/3');
        expect(bodies.single, json);
        final ch = clientFor('', status: 202);
        await ch.execute(3, action);
        expect(bodies.single, json);
      }
    });

    test('errors map as for channel actions', () async {
      await expectLater(
        clientFor('', status: 409).groups.execute(3, const TurnOn()),
        throwsA(isA<ActionRejected>()),
      );
      await expectLater(
        clientFor('', status: 403).groups.execute(3, const TurnOn()),
        throwsA(isA<Unauthorized>()),
      );
      await expectLater(
        clientFor('', status: 500).groups.execute(3, const TurnOn()),
        throwsA(isA<ServerError>()),
      );
      await expectLater(
        clientFor(TimeoutException('t')).groups.execute(3, const TurnOn()),
        throwsA(isA<NotReachable>()),
      );
    });
  });
}
