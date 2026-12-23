import 'dart:convert';
import 'dart:io';

import 'package:supla_fake_cloud/src/history.dart';
import 'package:supla_fake_cloud/src/state.dart';
import 'package:supla_fake_cloud/supla_fake_cloud.dart';
import 'package:test/test.dart';

const _token = 'fake-test-token.aHR0cDovL2xvY2FsaG9zdA';

void main() {
  late FakeSuplaCloud cloud;
  late HttpClient http;

  setUp(() async {
    cloud = await FakeSuplaCloud.start(token: _token, scopes: ['channels_r']);
    http = HttpClient();
  });

  tearDown(() async {
    http.close(force: true);
    await cloud.close();
  });

  Future<(int, Object?)> call(
    String method,
    String path, {
    Object? body,
    String? token = _token,
  }) async {
    final req = await http.openUrl(method, Uri.parse('${cloud.url}$path'));
    if (token != null) req.headers.set('authorization', 'Bearer $token');
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close();
    final text = await res.transform(utf8.decoder).join();
    return (res.statusCode, text.isEmpty ? null : jsonDecode(text));
  }

  Future<Map<String, dynamic>> channelByFunction(
    String function, {
    bool handmade = false,
  }) async {
    final (_, body) = await call('GET', '/api/3/channels?include=state');
    return (body as List).cast<Map<String, dynamic>>().firstWhere(
      (c) =>
          c['function']['name'] == function &&
          (c['_handmade'] == true) == handmade,
    );
  }

  Future<Map<String, dynamic>> stateOf(int id) async {
    final (_, body) = await call('GET', '/api/3/channels/states');
    return ((body as Map)['states'] as List)
        .cast<Map<String, dynamic>>()
        .firstWhere((s) => s['id'] == id)['state'];
  }

  test('user-icons serves images for known ids only', () async {
    final (status, body) = await call(
      'GET',
      '/api/3/user-icons?ids=1,999&include=images',
    );
    expect(status, 200);
    final icons = (body as List).cast<Map<String, dynamic>>();
    expect(icons, hasLength(1));
    expect(icons.single['id'], 1);
    expect(icons.single['functionId'], 130);
    final images = (icons.single['images'] as List).cast<String>();
    expect(images, hasLength(2));
    for (final i in images) {
      expect(base64Decode(i).sublist(1, 4), 'PNG'.codeUnits);
    }
  });

  test('user-icons without include=images has no images', () async {
    final (_, body) = await call('GET', '/api/3/user-icons?ids=1');
    final icon = (body as List).single as Map;
    expect(icon.keys, containsAll(['id', 'functionId']));
    expect(icon.containsKey('images'), isFalse);
    expect(icon.containsKey('imagesDark'), isFalse);
  });

  test('user-icons needs the bearer token and obeys fail', () async {
    final (status, _) = await call(
      'GET',
      '/api/3/user-icons?ids=1',
      token: null,
    );
    expect(status, 401);
    await call('POST', '/_control/fail', body: {'status': 503});
    final (failed, _) = await call('GET', '/api/3/user-icons?ids=1');
    expect(failed, 503);
  });

  test('binds to 127.0.0.1 only', () {
    expect(cloud.address, InternetAddress.loopbackIPv4);
  });

  test('401 without or with a wrong bearer token', () async {
    expect((await call('GET', '/api/3/token-info', token: null)).$1, 401);
    expect((await call('GET', '/api/3/token-info', token: 'nope')).$1, 401);
  });

  test('token-info returns the configured scopes', () async {
    final (status, body) = await call('GET', '/api/3/token-info');
    expect(status, 200);
    expect((body as Map)['scope'], 'channels_r');
  });

  test('action not in possibleActions is 400', () async {
    final meter = await channelByFunction('THERMOMETER');
    final (status, _) = await call(
      'PATCH',
      '/api/3/channels/${meter['id']}',
      body: {'action': 'TURN_ON'},
    );
    expect(status, 400);
  });

  test('TURN_ON shows in the next /channels/states and /channels', () async {
    final sw = await channelByFunction('POWERSWITCH', handmade: true);
    final id = sw['id'] as int;
    final (status, _) = await call(
      'PATCH',
      '/api/3/channels/$id',
      body: {'action': 'TURN_ON'},
    );
    expect(status, 202);
    expect((await stateOf(id))['on'], true);
    expect(
      (await channelByFunction('POWERSWITCH', handmade: true))['state']['on'],
      true,
    );
  });

  test('HVAC_SET_TEMPERATURE is range checked and applied', () async {
    final t = await channelByFunction('HVAC_THERMOSTAT');
    final id = t['id'] as int;
    final bad = await call(
      'PATCH',
      '/api/3/channels/$id',
      body: {'action': 'HVAC_SET_TEMPERATURE', 'temperature': 99},
    );
    expect(bad.$1, 400);
    final ok = await call(
      'PATCH',
      '/api/3/channels/$id',
      body: {'action': 'HVAC_SET_TEMPERATURE', 'temperature': 21.5},
    );
    expect(ok.$1, 202);
    expect((await stateOf(id))['temperatureHeat'], 21.5);
  });

  test('shutter REVEAL and SHUT set the percent', () async {
    final s = await channelByFunction('CONTROLLINGTHEROLLERSHUTTER');
    final id = s['id'] as int;
    await call('PATCH', '/api/3/channels/$id', body: {'action': 'SHUT'});
    expect((await stateOf(id))['shut'], 100);
    await call('PATCH', '/api/3/channels/$id', body: {'action': 'REVEAL'});
    expect((await stateOf(id))['shut'], 0);
  });

  group('SHUT_PARTIALLY', () {
    Future<(int, int)> move(String function, Map<String, Object?> body) async {
      final c = await channelByFunction(function, handmade: true);
      final id = c['id'] as int;
      final (status, _) = await call(
        'PATCH',
        '/api/3/channels/$id',
        body: {'action': 'SHUT_PARTIALLY', ...body},
      );
      return (status, id);
    }

    test('facade blind takes percentage and tilt', () async {
      final (status, id) = await move('CONTROLLINGTHEFACADEBLIND', {
        'percentage': 40,
        'tilt': 20,
      });
      expect(status, 202);
      expect(await stateOf(id), containsPair('shut', 40));
      expect(await stateOf(id), containsPair('tiltPercent', 20));
    });

    test('facade blind takes tilt alone and keeps the position', () async {
      final (status, id) = await move('CONTROLLINGTHEFACADEBLIND', {
        'tilt': 30,
      });
      expect(status, 202);
      expect(await stateOf(id), containsPair('shut', 0));
      expect(await stateOf(id), containsPair('tiltPercent', 30));
    });

    test('SHUT on a facade blind sets the tilt to 100', () async {
      final c = await channelByFunction(
        'CONTROLLINGTHEFACADEBLIND',
        handmade: true,
      );
      final id = c['id'] as int;
      await call('PATCH', '/api/3/channels/$id', body: {'action': 'SHUT'});
      expect(await stateOf(id), containsPair('shut', 100));
      expect(await stateOf(id), containsPair('tiltPercent', 100));
    });

    test('roof window drops tilt', () async {
      final (status, id) = await move('CONTROLLINGTHEROOFWINDOW', {
        'percentage': 40,
        'tilt': 20,
      });
      expect(status, 202);
      final state = await stateOf(id);
      expect(state['shut'], 40);
      expect(state.containsKey('tiltPercent'), isFalse);
    });

    test('roof window refuses what the cloud refuses', () async {
      expect((await move('CONTROLLINGTHEROOFWINDOW', {'tilt': 20})).$1, 400);
      expect(
        (await move('CONTROLLINGTHEROOFWINDOW', {'percentage': 101})).$1,
        400,
      );
      expect(
        (await move('CONTROLLINGTHEROOFWINDOW', {
          'percentage': 40,
          'speed': 1,
        })).$1,
        400,
      );
      expect((await move('CONTROLLINGTHEROOFWINDOW', {})).$1, 400);
      expect(
        (await move('CONTROLLINGTHEROOFWINDOW', {'percentage': 4.5})).$1,
        400,
      );
    });
  });

  group('lights', () {
    Future<(int, int)> set(String function, Map<String, Object?> body) async {
      final c = await channelByFunction(function, handmade: true);
      final id = c['id'] as int;
      final (status, _) = await call(
        'PATCH',
        '/api/3/channels/$id',
        body: {'action': 'SET_RGBW_PARAMETERS', ...body},
      );
      return (status, id);
    }

    Future<(int, int)> act(String function, String action) async {
      final c = await channelByFunction(function, handmade: true);
      final id = c['id'] as int;
      final (status, _) = await call(
        'PATCH',
        '/api/3/channels/$id',
        body: {'action': action},
      );
      return (status, id);
    }

    test('brightness is stored and turns the light on', () async {
      final (status, id) = await set('DIMMER', {'brightness': 40});
      expect(status, 202);
      expect(await stateOf(id), containsPair('brightness', 40));
      expect(await stateOf(id), containsPair('on', true));
    });

    test('hue alone is stored', () async {
      final (status, id) = await set('RGBLIGHTING', {'hue': 200});
      expect(status, 202);
      expect(await stateOf(id), containsPair('hue', 200));
    });

    test('a key of an absent part is accepted and not stored', () async {
      final (status, id) = await set('DIMMER', {'white_temperature': 30});
      expect(status, 202);
      expect((await stateOf(id)).containsKey('white_temperature'), isFalse);
    });

    test('refuses what the cloud refuses', () async {
      for (final body in <Map<String, Object?>>[
        {},
        {'brightness': 101},
        {'brightness': -1},
        {'hue': 360},
        {'brightness': 40.5},
        {'brightness': 40, 'color': '#ff0000'},
      ]) {
        expect((await set('DIMMER', body)).$1, 400, reason: '$body');
      }
    });

    test('brightness 0 turns the light off', () async {
      final (_, id) = await set('DIMMER', {'brightness': 0});
      expect(await stateOf(id), containsPair('on', false));
    });

    test('TURN_OFF zeroes the levels and TURN_ON restores them', () async {
      final (status, id) = await act('DIMMER_CCT_AND_RGB', 'TURN_OFF');
      expect(status, 202);
      final off = await stateOf(id);
      expect(off['on'], false);
      expect(off['brightness'], 0);
      expect(off['color_brightness'], 0);
      expect(off['white_temperature'], 50);
      expect(off['hue'], 120);
      await act('DIMMER_CCT_AND_RGB', 'TURN_ON');
      final on = await stateOf(id);
      expect(on['on'], true);
      expect(on['brightness'], 60);
      expect(on['color_brightness'], 80);
    });

    test('TURN_ON on the staircase timer sets on', () async {
      final (status, id) = await act('STAIRCASETIMER', 'TURN_ON');
      expect(status, 202);
      expect(await stateOf(id), containsPair('on', true));
    });
  });

  group('thermostats', () {
    test('the hand-made 422 is cooling and TURN_OFF keeps the flags', () async {
      final id =
          (await channelByFunction(
                'HVAC_THERMOSTAT_HEAT_COOL',
                handmade: true,
              ))['id']
              as int;
      var state = await stateOf(id);
      expect(state['heating'], false);
      expect(state['cooling'], true);
      final (status, _) = await call(
        'PATCH',
        '/api/3/channels/$id',
        body: {'action': 'TURN_OFF'},
      );
      expect(status, 202);
      state = await stateOf(id);
      expect(state['mode'], 'OFF');
      expect(state['heating'], false);
      expect(state['cooling'], true);
    });

    // The hand-made 422 and a recorded 420.
    final cases = {'HVAC_THERMOSTAT_HEAT_COOL': true, 'HVAC_THERMOSTAT': false};

    for (final MapEntry(key: function, value: handmade) in cases.entries) {
      group(function, () {
        late int id;

        setUp(() async {
          id =
              (await channelByFunction(function, handmade: handmade))['id']
                  as int;
        });

        Future<int> send(String action, [Map<String, Object?>? extra]) async =>
            (await call(
              'PATCH',
              '/api/3/channels/$id',
              body: {'action': action, ...?extra},
            )).$1;

        test('TURN_OFF sets mode OFF and TURN_ON restores it', () async {
          final before = (await stateOf(id))['mode'];
          expect(await send('TURN_OFF'), 202);
          expect((await stateOf(id))['mode'], 'OFF');
          expect(await send('TURN_ON'), 202);
          expect((await stateOf(id))['mode'], before);
          expect((await stateOf(id)).containsKey('on'), isFalse);
        });

        test('TURN_ON on an on thermostat leaves its mode', () async {
          final before = (await stateOf(id))['mode'];
          expect(await send('TURN_ON'), 202);
          expect((await stateOf(id))['mode'], before);
          expect((await stateOf(id)).containsKey('on'), isFalse);
        });

        test('SWITCH_TO_PROGRAM_MODE and SWITCH_TO_MANUAL_MODE', () async {
          expect(await send('SWITCH_TO_PROGRAM_MODE'), 202);
          var state = await stateOf(id);
          expect(state['manual'], false);
          expect(state['weeklyScheduleTemporalOverride'], false);
          expect(await send('SWITCH_TO_MANUAL_MODE'), 202);
          state = await stateOf(id);
          expect(state['manual'], true);
          expect(state['weeklyScheduleTemporalOverride'], false);
        });

        // The 422 does not list HVAC_SET_TEMPERATURE.
        if (!handmade) {
          test(
            'HVAC_SET_TEMPERATURE with manual false sets the override',
            () async {
              await send('SWITCH_TO_PROGRAM_MODE');
              expect(
                await send('HVAC_SET_TEMPERATURE', {'temperature': 21}),
                202,
              );
              final state = await stateOf(id);
              expect(state['temperatureHeat'], 21);
              expect(state['weeklyScheduleTemporalOverride'], true);
            },
          );
        }
      });
    }

    group('HVAC_SET_TEMPERATURES', () {
      late int id;

      setUp(() async {
        id =
            (await channelByFunction(
                  'HVAC_THERMOSTAT_HEAT_COOL',
                  handmade: true,
                ))['id']
                as int;
      });

      Future<int> set(Map<String, Object?> body) async => (await call(
        'PATCH',
        '/api/3/channels/$id',
        body: {'action': 'HVAC_SET_TEMPERATURES', ...body},
      )).$1;

      test('heat alone is stored and cool is unchanged', () async {
        expect(await set({'temperatureHeat': 19}), 202);
        final state = await stateOf(id);
        expect(state['temperatureHeat'], 19);
        expect(state['temperatureCool'], 24);
      });

      test('both are checked against the gap', () async {
        expect(await set({'temperatureHeat': 23, 'temperatureCool': 24}), 400);
        expect(await set({'temperatureHeat': 22, 'temperatureCool': 24}), 202);
        final state = await stateOf(id);
        expect(state['temperatureHeat'], 22);
        expect(state['temperatureCool'], 24);
      });

      test('one value has no gap check', () async {
        expect(await set({'temperatureHeat': 23}), 202);
        expect(await set({'temperatureCool': 21}), 202);
      });

      test('refuses what the cloud refuses', () async {
        expect(await set({'temperatureHeat': 50}), 400);
        expect(await set({'temperatureCool': 4}), 400);
        expect(await set({'mode': 'HEAT'}), 400);
        expect(await set({}), 400);
        expect(await set({'temperatureHeat': '19'}), 400);
        expect(await set({'temperatureHeat': 19, 'mode': 'HEAT'}), 400);
        expect((await stateOf(id))['temperatureHeat'], 20);
      });

      test('with manual false it sets the override', () async {
        await call(
          'PATCH',
          '/api/3/channels/$id',
          body: {'action': 'SWITCH_TO_PROGRAM_MODE'},
        );
        expect(await set({'temperatureCool': 26}), 202);
        expect((await stateOf(id))['weeklyScheduleTemporalOverride'], true);
      });
    });
  });

  group('open and close actions', () {
    Future<List<Map<String, dynamic>>> allByFunction(
      String function, {
      required bool handmade,
    }) async {
      final (_, body) = await call('GET', '/api/3/channels?include=state');
      return (body as List)
          .cast<Map<String, dynamic>>()
          .where(
            (c) =>
                c['function']['name'] == function &&
                (c['_handmade'] == true) == handmade,
          )
          .toList();
    }

    Future<int> send(int id, Map<String, Object?> body) async =>
        (await call('PATCH', '/api/3/channels/$id', body: body)).$1;

    Future<int> gateWith({required bool hi}) async {
      final gates = await allByFunction('CONTROLLINGTHEGATE', handmade: true);
      return gates.firstWhere(
            (g) => (g['state'] as Map).containsKey('hi') == hi,
          )['id']
          as int;
    }

    test('OPEN, CLOSE and OPEN_CLOSE move the gate sensor', () async {
      final id = await gateWith(hi: true);
      expect((await stateOf(id))['hi'], true);
      expect(await send(id, {'action': 'OPEN'}), 202);
      expect((await stateOf(id))['hi'], false);
      expect(await send(id, {'action': 'CLOSE'}), 202);
      expect((await stateOf(id))['hi'], true);
      expect(await send(id, {'action': 'OPEN_CLOSE'}), 202);
      expect((await stateOf(id))['hi'], false);
      expect(await send(id, {'action': 'OPEN_CLOSE'}), 202);
      expect((await stateOf(id))['hi'], true);
    });

    test('the garage door sensor moves too', () async {
      final door = (await allByFunction(
        'CONTROLLINGTHEGARAGEDOOR',
        handmade: true,
      )).single;
      final id = door['id'] as int;
      expect((await stateOf(id))['hi'], false);
      expect(await send(id, {'action': 'CLOSE'}), 202);
      expect((await stateOf(id))['hi'], true);
    });

    test('a gate without a sensor and the locks keep their state', () async {
      final ids = [
        await gateWith(hi: false),
        for (final f in ['CONTROLLINGTHEGATEWAYLOCK', 'CONTROLLINGTHEDOORLOCK'])
          (await allByFunction(f, handmade: true)).single['id'] as int,
      ];
      for (final id in ids) {
        final before = jsonEncode(await stateOf(id));
        expect(await send(id, {'action': 'OPEN'}), 202);
        expect(jsonEncode(await stateOf(id)), before);
      }
    });

    test('an extra key is 400', () async {
      final id = await gateWith(hi: true);
      for (final a in ['OPEN', 'CLOSE', 'OPEN_CLOSE']) {
        expect(await send(id, {'action': a, 'percentage': 5}), 400);
      }
      expect((await stateOf(id))['hi'], true);
    });

    test('OPEN on the flooded valve is 409 and CLOSE is 202', () async {
      // The first hand-made valve; the groups' members come after it.
      final valve = (await allByFunction(
        'VALVEOPENCLOSE',
        handmade: true,
      )).first;
      final id = valve['id'] as int;
      expect(await send(id, {'action': 'OPEN'}), 409);
      expect((await stateOf(id))['closed'], true);
      expect(await send(id, {'action': 'CLOSE'}), 202);
      expect((await stateOf(id))['closed'], true);
    });

    test('the recorded valve closes and opens', () async {
      final valve = (await allByFunction(
        'VALVEOPENCLOSE',
        handmade: false,
      )).single;
      final id = valve['id'] as int;
      expect(await send(id, {'action': 'CLOSE'}), 202);
      expect((await stateOf(id))['closed'], true);
      expect(await send(id, {'action': 'OPEN'}), 202);
      expect((await stateOf(id))['closed'], false);
    });

    test('OPEN on a valve with a missing flag is 409', () async {
      final dir = Directory.systemTemp.createTempSync('fake-cloud-');
      addTearDown(() => dir.deleteSync(recursive: true));
      for (final f in Directory('fixtures').listSync().whereType<File>()) {
        f.copySync('${dir.path}/${f.uri.pathSegments.last}');
      }
      final state = CloudState(dir.path);
      final valve = state.channels.firstWhere(
        (c) => c['functionId'] == 500 && c['_handmade'] != true,
      );
      final id = valve['id'] as int;
      (state.states[id]!['state'] as Map).remove('flooding');
      expect(
        () => state.apply(id, {'action': 'OPEN'}),
        throwsA(isA<Rejected>().having((r) => r.status, 'status', 409)),
      );
    });

    test('OPEN on a valve with no state is 409 and adds none', () {
      final dir = Directory.systemTemp.createTempSync('fake-cloud-');
      addTearDown(() => dir.deleteSync(recursive: true));
      for (final f in Directory('fixtures').listSync().whereType<File>()) {
        f.copySync('${dir.path}/${f.uri.pathSegments.last}');
      }
      final state = CloudState(dir.path);
      final id =
          state.channels.firstWhere((c) => c['functionId'] == 500)['id'] as int;
      state.states[id]!.remove('state');
      expect(
        () => state.apply(id, {'action': 'OPEN'}),
        throwsA(isA<Rejected>().having((r) => r.status, 'status', 409)),
      );
      expect(state.states[id]!['state'], isNull);
    });

    test('a lock with hi true keeps it on every open-close action', () {
      final dir = Directory.systemTemp.createTempSync('fake-cloud-');
      addTearDown(() => dir.deleteSync(recursive: true));
      for (final f in Directory('fixtures').listSync().whereType<File>()) {
        f.copySync('${dir.path}/${f.uri.pathSegments.last}');
      }
      final state = CloudState(dir.path);
      for (final fn in [10, 90]) {
        final lock = state.channels.firstWhere((c) => c['functionId'] == fn);
        // The fixture locks allow only OPEN; widen so the guard is reached.
        lock['possibleActions'] = [
          for (final a in ['OPEN', 'CLOSE', 'OPEN_CLOSE']) {'name': a},
        ];
        final id = lock['id'] as int;
        final s = (state.states[id]!['state'] ??= <String, dynamic>{}) as Map;
        s['hi'] = true;
        for (final a in ['OPEN', 'CLOSE', 'OPEN_CLOSE']) {
          state.apply(id, {'action': a});
          expect(s['hi'], true, reason: '$fn $a');
        }
      }
    });
  });

  test('TURN_ON on an off thermostat with no stored mode gives HEAT', () {
    final dir = Directory.systemTemp.createTempSync('fake-cloud-');
    addTearDown(() => dir.deleteSync(recursive: true));
    for (final f in Directory('fixtures').listSync().whereType<File>()) {
      f.copySync('${dir.path}/${f.uri.pathSegments.last}');
    }
    final cloud = CloudState(dir.path);
    final channel = cloud.channels.firstWhere((c) => c['functionId'] == 420);
    final id = channel['id'] as int;
    (cloud.states[id]!['state'] as Map)['mode'] = 'OFF';
    cloud.apply(id, {'action': 'TURN_ON'});
    expect((cloud.states[id]!['state'] as Map)['mode'], 'HEAT');
  });

  test('actions lists accepted actions until reset', () async {
    final s = await channelByFunction('CONTROLLINGTHEROLLERSHUTTER');
    final id = s['id'] as int;
    await call('PATCH', '/api/3/channels/$id', body: {'action': 'STOP'});
    await call('PATCH', '/api/3/channels/$id', body: {'action': 'BOGUS'});
    final (status, body) = await call('GET', '/_control/actions');
    expect(status, 200);
    expect(body, [
      {'channelId': id, 'action': 'STOP'},
    ]);
    await call('POST', '/_control/reset');
    expect((await call('GET', '/_control/actions')).$2, isEmpty);
  });

  test('device offline sets connected false', () async {
    final t = await channelByFunction('HVAC_THERMOSTAT');
    final dev = t['iodeviceId'];
    final (status, _) = await call('POST', '/_control/devices/$dev/offline');
    expect(status, 204);
    final (_, body) = await call('GET', '/api/3/channels/states');
    final devices = ((body as Map)['devices'] as List).cast<Map>();
    expect(devices.firstWhere((d) => d['id'] == dev)['connected'], false);
  });

  test('revoke-token makes the next request 401', () async {
    expect((await call('GET', '/api/3/token-info')).$1, 200);
    await call('POST', '/_control/revoke-token');
    expect((await call('GET', '/api/3/token-info')).$1, 401);
  });

  test('fail with status affects only the next request', () async {
    await call('POST', '/_control/fail', body: {'status': 500});
    expect((await call('GET', '/api/3/token-info')).$1, 500);
    expect((await call('GET', '/api/3/token-info')).$1, 200);
  });

  test('fail with delayMs delays the next request', () async {
    await call('POST', '/_control/fail', body: {'delayMs': 300});
    final watch = Stopwatch()..start();
    expect((await call('GET', '/api/3/token-info')).$1, 200);
    expect(watch.elapsedMilliseconds, greaterThanOrEqualTo(280));
  });

  test(
    'malformed control and PATCH bodies are 400 and the server lives',
    () async {
      final sw = await channelByFunction('POWERSWITCH', handmade: true);
      for (final body in <Object>[
        [1],
        {'status': '500'},
        {'delayMs': 'x'},
      ]) {
        expect((await call('POST', '/_control/fail', body: body)).$1, 400);
      }
      for (final body in <Object>[
        [1],
        {'action': 5},
        {'action': 'HVAC_SET_TEMPERATURE', 'temperature': 'hot'},
      ]) {
        expect(
          (await call('PATCH', '/api/3/channels/${sw['id']}', body: body)).$1,
          400,
        );
      }
      expect((await call('GET', '/api/3/token-info')).$1, 200);
    },
  );

  test(
    'default fixtures resolve independent of the working directory',
    () async {
      final saved = Directory.current;
      Directory.current = Directory.systemTemp;
      try {
        final other = await FakeSuplaCloud.start(token: _token);
        final req = await http.getUrl(Uri.parse('${other.url}/api/3/channels'));
        req.headers.set('authorization', 'Bearer $_token');
        final res = await req.close();
        await res.drain<void>();
        expect(res.statusCode, 200);
        await other.close();
      } finally {
        Directory.current = saved;
      }
    },
  );

  test('an explicit fixtures dir is used', () async {
    final dir = await FakeSuplaCloud.defaultFixturesDir();
    final other = await FakeSuplaCloud.start(token: _token, fixturesDir: dir);
    final req = await http.getUrl(Uri.parse('${other.url}/api/3/token-info'));
    req.headers.set('authorization', 'Bearer $_token');
    final res = await req.close();
    await res.drain<void>();
    expect(res.statusCode, 200);
    await other.close();
  });

  test('reset restores the fixtures', () async {
    final sw = await channelByFunction('POWERSWITCH', handmade: true);
    final id = sw['id'] as int;
    await call('PATCH', '/api/3/channels/$id', body: {'action': 'TURN_ON'});
    await call('POST', '/_control/revoke-token');
    await call('POST', '/_control/reset');
    expect((await stateOf(id))['on'], isNot(true));
  });

  group('measurement-logs', () {
    Future<(int, Object?)> logs(int id, [String query = '']) =>
        call('GET', '/api/3/channels/$id/measurement-logs$query');

    test('serves ascending 10-minute rows of the last 31 days', () async {
      final id = (await channelByFunction('THERMOMETER'))['id'] as int;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final (status, body) = await logs(id, '?order=ASC&afterTimestamp=0');
      final rows = (body as List).cast<Map<String, dynamic>>();
      expect(status, 200);
      final times = [for (final r in rows) r['date_timestamp'] as int];
      expect(times.first, greaterThanOrEqualTo(now - 31 * 86400));
      expect(times.last, lessThanOrEqualTo(now));
      expect(times, orderedEquals([...times]..sort()));
      for (var i = 1; i < times.length; i++) {
        expect(times[i] - times[i - 1], 600);
      }
      expect(rows.first['temperature'], isA<num>());
    });

    test('honours afterTimestamp and limit', () async {
      final id = (await channelByFunction('THERMOMETER'))['id'] as int;
      final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final after = now - 3600;
      final (_, all) = await logs(id, '?afterTimestamp=$after');
      expect(
        (all as List).map((r) => (r as Map)['date_timestamp'] as int),
        everyElement(greaterThan(after)),
      );
      expect(all, isNotEmpty);
      final (_, two) = await logs(id, '?afterTimestamp=$after&limit=2');
      expect(two, hasLength(2));
      expect((two as List).first, all.first);
    });

    test('rejects a limit above 10000', () async {
      final id = (await channelByFunction('THERMOMETER'))['id'] as int;
      expect((await logs(id, '?limit=10001')).$1, 400);
      expect((await logs(id, '?limit=10000')).$1, 200);
    });

    test('rejects a function without history', () async {
      final id =
          (await channelByFunction('POWERSWITCH', handmade: true))['id'] as int;
      expect((await logs(id)).$1, 400);
    });

    test('answers 404 for an unknown channel', () async {
      expect((await logs(999999)).$1, 404);
    });

    test('answers 401 without a valid token', () async {
      final id = (await channelByFunction('THERMOMETER'))['id'] as int;
      expect(
        (await call(
          'GET',
          '/api/3/channels/$id/measurement-logs',
          token: null,
        )).$1,
        401,
      );
      expect(
        (await call(
          'GET',
          '/api/3/channels/$id/measurement-logs',
          token: 'wrong',
        )).$1,
        401,
      );
    });

    test('applies /_control/fail', () async {
      final id = (await channelByFunction('THERMOMETER'))['id'] as int;
      await call('POST', '/_control/fail', body: {'status': 503});
      expect((await logs(id)).$1, 503);
    });

    test('meter rows rise; only phase1_fae is set', () async {
      final id = (await channelByFunction('ELECTRICITYMETER'))['id'] as int;
      final (_, body) = await logs(id, '?limit=3');
      final rows = (body as List).cast<Map<String, dynamic>>();
      expect(rows[0]['phase1_fae'], lessThan(rows[2]['phase1_fae'] as num));
      expect(rows.first['phase2_fae'], isNull);
    });

    // The fixtures hold no 315 channel, so the row generator is called directly.
    test('function 315 rows are counter rows, not meter rows', () {
      final rows = historyRows(315, after: 0, limit: 3, now: DateTime.now())!;
      expect(
        rows[0]['calculated_value'],
        lessThan(rows[2]['calculated_value'] as num),
      );
      expect(rows.first.keys.where((k) => k.contains('_fae')), isEmpty);
    });
  });

  group('PUT /channels/{id}', () {
    late int id;
    late Map<String, dynamic> schedule;

    Map<String, dynamic> copy(Object? v) =>
        jsonDecode(jsonEncode(v)) as Map<String, dynamic>;

    Future<Map<String, dynamic>> channel() async {
      final (_, body) = await call('GET', '/api/3/channels');
      return (body as List).cast<Map<String, dynamic>>().firstWhere(
        (c) => c['id'] == id,
      );
    }

    Future<Map<String, dynamic>> stored() async =>
        copy((await channel())['config']['weeklySchedule']);

    Future<int> put(Object? body, {int? channelId}) async => (await call(
      'PUT',
      '/api/3/channels/${channelId ?? id}',
      body: body,
    )).$1;

    Future<int> save(
      Map<String, dynamic> next, {
      Map<String, dynamic>? before,
    }) => put({
      'config': {'weeklySchedule': next},
      if (before != null) 'configBefore': {'weeklySchedule': before},
    });

    // The schedule with program 1 set to [heat].
    Map<String, dynamic> withHeat(num heat) {
      final s = copy(schedule);
      s['programSettings']['1']['setpointTemperatureHeat'] = heat;
      return s;
    }

    setUp(() async {
      await cloud.close();
      cloud = await FakeSuplaCloud.start(
        token: _token,
        scopes: ['channels_r', 'channels_rw', 'channels_ea'],
      );
      final c = await channelByFunction(
        'HVAC_THERMOSTAT_HEAT_COOL',
        handmade: true,
      );
      id = c['id'] as int;
      schedule = copy(c['config']['weeklySchedule']);
      for (final p in schedule['programSettings'].values) {
        p['setpointTemperatureCool'] = null;
      }
    });

    test('renames and the next list shows the caption', () async {
      final (status, body) = await call(
        'PUT',
        '/api/3/channels/$id',
        body: {'caption': 'Salon'},
      );
      expect(status, 200);
      expect((body as Map)['caption'], 'Salon');
      expect((await channel())['caption'], 'Salon');
    });

    test('rejects bad captions, extra keys and unknown ids', () async {
      expect(await put({'caption': 'x' * 100}), 200);
      expect(await put({'caption': 'x' * 101}), 400);
      expect(await put({'caption': 5}), 400);
      expect(await put({'caption': 'a', 'other': 1}), 400);
      expect(await put({'other': 1}), 400);
      expect(await put({'caption': 'a'}, channelId: 999999), 404);
    });

    test(
      'rejects config other than a schedule on a channel with one',
      () async {
        expect(
          await put({
            'config': {'weeklySchedule': schedule, 'other': 1},
          }),
          400,
        );
        expect(
          await put({
            'config': {'other': 1},
          }),
          400,
        );
        final plain = await channelByFunction('HVAC_THERMOSTAT');
        expect(
          await put({
            'config': {'weeklySchedule': schedule},
          }, channelId: plain['id'] as int),
          400,
        );
      },
    );

    test('rejects an invalid schedule', () async {
      final short = copy(schedule);
      (short['quarters'] as List).removeLast();
      expect(await save(short), 400);

      final unknown = copy(schedule);
      unknown['quarters'][0] = 9;
      expect(await save(unknown), 400);

      final text = copy(schedule);
      text['quarters'][0] = 'a';
      expect(await save(text), 400);

      final missing = copy(schedule);
      (missing['programSettings']['1'] as Map).remove(
        'setpointTemperatureCool',
      );
      expect(await save(missing), 400);

      expect(await save(withHeat(4)), 400);
      expect(await save(withHeat(31)), 400);

      final gap = copy(schedule);
      gap['programSettings']['1'] = {
        'mode': 'HEAT_COOL',
        'setpointTemperatureHeat': 20,
        'setpointTemperatureCool': 21,
      };
      expect(await save(gap), 400);
      gap['programSettings']['1']['setpointTemperatureCool'] = 22;
      expect(await save(gap), 200);
    });

    test('stores a valid save with a matching configBefore', () async {
      final next = withHeat(22);
      expect(await save(next, before: await stored()), 200);
      expect(await stored(), next);
    });

    test('answers 409 when the schedule changed since it was loaded', () async {
      final loaded = await stored();
      final other = withHeat(19);
      cloud.setSchedule(id, other);
      expect(await save(withHeat(23), before: loaded), 409);
      expect(await stored(), other);
    });

    test('a save equal to the stored schedule is a no-op', () async {
      final loaded = await stored();
      cloud.setSchedule(id, withHeat(19));
      expect(await save(withHeat(19), before: loaded), 200);
      expect(await stored(), withHeat(19));
    });

    test('a save equal to configBefore keeps the stored schedule', () async {
      final loaded = copy(schedule);
      cloud.setSchedule(id, withHeat(19));
      expect(await save(loaded, before: loaded), 200);
      expect(await stored(), withHeat(19));
    });

    test('answers 403 without channels_rw', () async {
      await cloud.close();
      cloud = await FakeSuplaCloud.start(
        token: _token,
        scopes: ['channels_r', 'channels_ea'],
      );
      expect(await put({'caption': 'a'}), 403);
      expect(await save(schedule), 403);
    });

    test('reset restores the fixture caption and schedule', () async {
      final caption = (await channel())['caption'];
      final original = await stored();
      expect(await put({'caption': 'Salon'}), 200);
      expect(await save(withHeat(22)), 200);
      expect((await call('POST', '/_control/reset')).$1, 204);
      expect((await channel())['caption'], caption);
      expect(await stored(), original);
    });
  });

  group('email sign-in', () {
    const email = 'a@ostoja.test';
    const password = 'pw-123';

    Future<FakeSuplaCloud> startWith({String? advertiseUrl}) async {
      await cloud.close();
      return cloud = await FakeSuplaCloud.start(
        token: _token,
        email: email,
        password: password,
        advertiseUrl: advertiseUrl,
      );
    }

    Future<(int, Object?)> login([String pw = password]) => call(
      'POST',
      '/api/webapp-auth',
      body: {'username': email, 'password': pw},
      token: null,
    );

    Future<String> webapp() async {
      final (_, body) = await login();
      return (body as Map)['access_token'] as String;
    }

    String decodeSuffix(String token) => utf8.decode(
      base64Url.decode(base64Url.normalize(token.split('.').last)),
    );

    const pats = '/api/3/oauth-personal-tokens';

    test('tokens decode to the server url by default', () async {
      await startWith();
      final (_, body) = await login();
      final map = body as Map;
      expect(decodeSuffix(map['access_token'] as String), cloud.url);
      expect(map['target_url'], cloud.url);
    });

    test('tokens and target_url use advertiseUrl', () async {
      await startWith(advertiseUrl: 'http://10.0.2.2:9');
      final (_, body) = await login();
      final map = body as Map;
      expect(decodeSuffix(map['access_token'] as String), 'http://10.0.2.2:9');
      expect(map['target_url'], 'http://10.0.2.2:9');
      final (_, created) = await call(
        'POST',
        pats,
        body: {'name': 'n', 'scope': 'channels_r'},
        token: map['access_token'] as String,
      );
      expect(
        decodeSuffix((created as Map)['token'] as String),
        'http://10.0.2.2:9',
      );
    });

    test('right credentials give a token valid for 1200 s', () async {
      await startWith();
      final (status, body) = await login();
      expect(status, 200);
      expect((body as Map)['expires_in'], 1200);
    });

    test('a wrong password gives 401, the third failure 429', () async {
      await startWith();
      expect((await login('x')).$1, 401);
      expect((await login('x')).$1, 401);
      final (status, body) = await login('x');
      expect(status, 429);
      expect(body, {'error': 'locked'});
      expect((await login()).$1, 429);
      expect((await call('POST', '/_control/reset')).$1, 204);
      expect((await login()).$1, 200);
    });

    test('a success resets the failure count', () async {
      await startWith();
      expect((await login('x')).$1, 401);
      expect((await login('x')).$1, 401);
      expect((await login()).$1, 200);
      expect((await login('x')).$1, 401);
    });

    test(
      'account-disabled gives 409, reset clears it and the tokens',
      () async {
        await startWith();
        final t = await webapp();
        expect((await call('POST', '/_control/account-disabled')).$1, 204);
        expect((await login()).$1, 409);
        await call('POST', '/_control/reset');
        expect((await login()).$1, 200);
        expect((await call('GET', pats, token: t)).$1, 401);
      },
    );

    test('is 404 without email and password', () async {
      expect((await login()).$1, 404);
    });

    test('a webapp token creates, lists and deletes PATs', () async {
      await startWith();
      final t = await webapp();
      final (status, created) = await call(
        'POST',
        pats,
        body: {'name': 'Ostoja · x', 'scope': 'channels_r locations_r'},
        token: t,
      );
      expect(status, 200);
      final id = (created as Map)['id'];
      expect(created['name'], 'Ostoja · x');
      final (_, list) = await call('GET', pats, token: t);
      expect(list, [
        {'id': id, 'name': 'Ostoja · x'},
      ]);
      expect((await call('GET', '/_control/personal-tokens')).$2, [
        {'id': id, 'name': 'Ostoja · x'},
      ]);
      expect((await call('DELETE', '$pats/$id', token: t)).$1, 204);
      expect((await call('GET', pats, token: t)).$2, isEmpty);
    });

    test('the start token and a PAT get 403 on the PAT routes', () async {
      await startWith();
      final t = await webapp();
      final (_, created) = await call(
        'POST',
        pats,
        body: {'name': 'n', 'scope': 'channels_r'},
        token: t,
      );
      final pat = (created as Map)['token'] as String;
      for (final token in [_token, pat]) {
        expect((await call('GET', pats, token: token)).$1, 403);
        expect(
          (await call(
            'POST',
            pats,
            body: {'name': 'n', 'scope': 'channels_r'},
            token: token,
          )).$1,
          403,
        );
        expect((await call('DELETE', '$pats/1', token: token)).$1, 403);
      }
    });

    test('POST rejects an empty name and an unknown scope', () async {
      await startWith();
      final t = await webapp();
      for (final body in [
        {'name': '', 'scope': 'channels_r'},
        {'name': 'n', 'scope': 'channels_r bogus'},
        {'scope': 'channels_r'},
      ]) {
        expect((await call('POST', pats, body: body, token: t)).$1, 400);
      }
    });

    test('a PAT may carry the fourteen required scopes', () async {
      await startWith();
      final t = await webapp();
      final scope =
          'channels_r channels_rw channels_ea locations_r scenes_r scenes_ea '
          'channelgroups_r channelgroups_ea schedules_r schedules_rw '
          'iodevices_r clientapps_r accessids_r account_r';
      final (status, _) = await call(
        'POST',
        pats,
        body: {'name': 'n', 'scope': scope},
        token: t,
      );
      expect(status, 200);
    });

    test('start(token:) reports the fixture\'s fourteen scopes', () async {
      await cloud.close();
      cloud = await FakeSuplaCloud.start(token: _token);
      final (_, info) = await call('GET', '/api/3/token-info');
      expect(
        (info as Map)['scope'],
        'channels_r channels_rw channels_ea locations_r scenes_r scenes_ea '
        'channelgroups_r channelgroups_ea schedules_r schedules_rw '
        'iodevices_r clientapps_r accessids_r account_r',
      );
    });

    test('a PAT works as bearer with its scopes until deleted', () async {
      await startWith();
      final t = await webapp();
      final (_, created) = await call(
        'POST',
        pats,
        body: {'name': 'n', 'scope': 'channels_r locations_r'},
        token: t,
      );
      final pat = (created as Map)['token'] as String;
      final (status, info) = await call('GET', '/api/3/token-info', token: pat);
      expect(status, 200);
      expect((info as Map)['scope'], 'channels_r locations_r');
      await call('DELETE', '$pats/${created['id']}', token: t);
      expect((await call('GET', '/api/3/token-info', token: pat)).$1, 401);
    });

    const info = '/api/3/token-info';
    const logout = '/api/3/logout';

    test('token-info of a webapp token lists its own scopes', () async {
      await startWith();
      final (_, own) = await call('GET', info);
      final (status, body) = await call('GET', info, token: await webapp());
      expect(status, 200);
      final scopes = ((body as Map)['scope'] as String).split(' ');
      expect(
        scopes,
        containsAll([
          ...((own as Map)['scope'] as String).split(' '),
          'iodevices_rw',
        ]),
      );
      expect(scopes, isNot(contains('offline_access')));
      expect(body['userShortUniqueId'], own['userShortUniqueId']);
    });

    test('logout revokes only the webapp token that asks', () async {
      await startWith();
      final t = await webapp();
      final other = await webapp();
      final (status, body) = await call('POST', logout, token: t);
      expect(status, 204);
      expect(body, isNull);
      expect((await call('GET', info, token: t)).$1, 401);
      expect((await call('GET', pats, token: t)).$1, 401);
      expect((await call('GET', info, token: other)).$1, 200);
      expect((await call('GET', pats, token: other)).$1, 200);
    });

    test('logout is 403 for the start token and a PAT', () async {
      await startWith();
      final (_, created) = await call(
        'POST',
        pats,
        body: {'name': 'n', 'scope': 'channels_r'},
        token: await webapp(),
      );
      final pat = (created as Map)['token'] as String;
      for (final token in [_token, pat]) {
        expect((await call('POST', logout, token: token)).$1, 403);
        expect((await call('GET', info, token: token)).$1, 200);
      }
      expect((await call('POST', logout, token: 'nope')).$1, 401);
    });

    test('a webapp token is refused on other routes', () async {
      await startWith();
      final t = await webapp();
      expect((await call('GET', '/api/3/channels', token: t)).$1, 401);
    });
  });

  group('scenes and groups', () {
    const all = [
      'channels_r',
      'channels_rw',
      'channels_ea',
      'locations_r',
      'scenes_r',
      'scenes_ea',
      'channelgroups_r',
      'channelgroups_ea',
      'schedules_r',
      'schedules_rw',
    ];

    Future<void> startWith(List<String> scopes, {String? dir}) async {
      await cloud.close();
      cloud = await FakeSuplaCloud.start(
        token: _token,
        scopes: scopes,
        fixturesDir: dir,
      );
    }

    Future<Map<String, dynamic>> byCaption(String path, String caption) async {
      final (_, body) = await call('GET', '$path?include=state');
      return (body as List).cast<Map<String, dynamic>>().firstWhere(
        (e) => e['caption'] == caption,
      );
    }

    Future<Map<String, dynamic>> scene(String caption) =>
        byCaption('/api/3/scenes', caption);
    Future<Map<String, dynamic>> grp(String caption) =>
        byCaption('/api/3/channel-groups', caption);

    Future<int> execute(Map<String, dynamic> scene, String action) async =>
        (await call(
          'PATCH',
          '/api/3/scenes/${scene['id']}',
          body: {'action': action},
        )).$1;

    Future<int> groupAction(Map<String, dynamic> g, String action) async =>
        (await call(
          'PATCH',
          '/api/3/channel-groups/${g['id']}',
          body: {'action': action},
        )).$1;

    Future<Map<String, dynamic>> member(Map<String, dynamic> g, int i) async {
      final state = (g['state'] as Map);
      return (state['${(g['state'] as Map).keys.toList()[i]}'])
          as Map<String, dynamic>;
    }

    setUp(() => startWith(all));

    test('lists serve the entries without the fake-only keys', () async {
      for (final path in ['/api/3/scenes', '/api/3/channel-groups']) {
        final (status, body) = await call('GET', '$path?include=state');
        expect(status, 200);
        for (final e in (body as List).cast<Map<String, dynamic>>()) {
          expect(e.keys, isNot(contains('_handmade')));
          expect(e.keys, isNot(contains('_members')));
          expect(e.keys, isNot(contains('_runningMs')));
          expect(e['state'], isA<Map>());
        }
        final (_, bare) = await call('GET', path);
        expect((bare as List).first, isNot(contains('state')));
      }
      expect(
        (await channelByFunction('POWERSWITCH', handmade: true))['_handmade'],
        isTrue,
      );
    });

    test(
      'a group state is built from its members and follows actions',
      () async {
        final g = await grp('Hand-made switch group');
        expect((g['state'] as Map).keys, hasLength(3));
        final id = int.parse((g['state'] as Map).keys.first as String);
        expect((await member(g, 0))['on'], false);
        await call('PATCH', '/api/3/channels/$id', body: {'action': 'TURN_ON'});
        final after = await grp('Hand-made switch group');
        expect((after['state'] as Map)['$id']['on'], true);
      },
    );

    test('a recorded group gets hand-made channels of its function', () async {
      final dir = Directory.systemTemp.createTempSync('fake_groups');
      addTearDown(() => dir.deleteSync(recursive: true));
      for (final f in Directory(
        await FakeSuplaCloud.defaultFixturesDir(),
      ).listSync()) {
        if (f is File) f.copySync('${dir.path}/${f.uri.pathSegments.last}');
      }
      Map<String, dynamic> recorded(int id, int function, String caption) => {
        'id': id,
        'caption': caption,
        'functionId': function,
        'hidden': false,
        'possibleActions': [
          {'id': 60, 'name': 'TURN_ON'},
        ],
      };
      File('${dir.path}/channel_groups.json').writeAsStringSync(
        jsonEncode([
          recorded(1, 130, 'Recorded switch'),
          recorded(2, 999, 'Recorded other'),
        ]),
      );
      await startWith(all, dir: dir.path);
      final switches = await grp('Recorded switch');
      final handmade = (await call('GET', '/api/3/channels')).$2 as List;
      final expected = {
        for (final c in handmade.cast<Map>())
          if (c['_handmade'] == true && c['functionId'] == 130) '${c['id']}',
      };
      expect(expected, isNotEmpty);
      expect((switches['state'] as Map).keys.toSet(), expected);
      expect((await grp('Recorded other'))['state'], isEmpty);
    });

    test(
      'scenes start idle except the running one, also after reset',
      () async {
        Future<void> check() async {
          expect(
            (await scene('Hand-made running scene'))['state']['executing'],
            true,
          );
          for (final c in ['idle', 'disabled', 'hidden']) {
            expect(
              (await scene('Hand-made $c scene'))['state']['executing'],
              false,
            );
          }
        }

        await check();
        final idle = await scene('Hand-made idle scene');
        expect(await execute(idle, 'EXECUTE'), 202);
        await call(
          'POST',
          '/_control/scenes/${idle['id']}/running',
          body: {'ms': 0},
        );
        await call('POST', '/_control/reset');
        await check();
      },
    );

    test('EXECUTE runs the scene for its time, then it is idle', () async {
      final idle = await scene('Hand-made idle scene');
      expect(await execute(idle, 'EXECUTE'), 202);
      final running = (await scene('Hand-made idle scene'))['state'] as Map;
      expect(running['executing'], true);
      expect(
        running['millisecondsToEnd'],
        inInclusiveRange(1, idle['estimatedExecutionTime'] as int),
      );
      expect(await execute(idle, 'EXECUTE'), 409);
      await call(
        'POST',
        '/_control/scenes/${idle['id']}/running',
        body: {'ms': 50},
      );
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(
        (await scene('Hand-made idle scene'))['state']['executing'],
        false,
      );
      expect(await execute(idle, 'EXECUTE'), 202);
    });

    test('INTERRUPT makes the scene idle', () async {
      final running = await scene('Hand-made running scene');
      expect(await execute(running, 'EXECUTE'), 409);
      expect(await execute(running, 'INTERRUPT'), 202);
      expect(
        (await scene('Hand-made running scene'))['state']['executing'],
        false,
      );
    });

    test('the running control sets and clears the state', () async {
      final idle = await scene('Hand-made idle scene');
      final path = '/_control/scenes/${idle['id']}/running';
      expect((await call('POST', path, body: {'ms': 60000})).$1, 204);
      expect((await scene('Hand-made idle scene'))['state']['executing'], true);
      expect((await call('POST', path, body: {'ms': 0})).$1, 204);
      expect(
        (await scene('Hand-made idle scene'))['state']['executing'],
        false,
      );
      expect(
        (await call(
          'POST',
          '/_control/scenes/9999/running',
          body: {'ms': 1},
        )).$1,
        404,
      );
    });

    test('a group action not offered gives 400 and changes nothing', () async {
      final g = await grp('Hand-made switch group');
      expect(await groupAction(g, 'OPEN'), 400);
      expect(await groupAction(g, 'SHUT'), 400);
      final after = await grp('Hand-made switch group');
      expect(after['state'], g['state']);
      expect((await call('GET', '/_control/actions')).$2, isEmpty);
    });

    test('an accepted group action changes online members only', () async {
      final g = await grp('Hand-made switch group');
      final ids = (g['state'] as Map).keys.cast<String>().toList();
      final device = (await call('GET', '/api/3/channels')).$2 as List;
      final offlineDevice = device.cast<Map>().firstWhere(
        (c) => '${c['id']}' == ids.last,
      )['iodeviceId'];
      await call('POST', '/_control/devices/$offlineDevice/offline');
      expect(await groupAction(g, 'TURN_ON'), 202);
      final after = (await grp('Hand-made switch group'))['state'] as Map;
      for (final id in ids.take(ids.length - 1)) {
        expect(after[id]['on'], true);
      }
      expect(after[ids.last]['on'], false);
    });

    test('OPEN on a valve group with a flooded member opens it', () async {
      final g = await grp('Hand-made valve group');
      final members = (g['state'] as Map).values.cast<Map>();
      expect(members.any((m) => m['flooding'] == true), isTrue);
      expect(await groupAction(g, 'OPEN'), 202);
      final after = (await grp('Hand-made valve group'))['state'] as Map;
      expect(after.values.every((m) => (m as Map)['closed'] == false), isTrue);
    });

    test(
      'each PATCH adds one entry; channel entries keep their shape',
      () async {
        final g = await grp('Hand-made switch group');
        final s = await scene('Hand-made idle scene');
        final id = int.parse((g['state'] as Map).keys.first as String);
        await groupAction(g, 'TURN_ON');
        await execute(s, 'EXECUTE');
        await call(
          'PATCH',
          '/api/3/channels/$id',
          body: {'action': 'TURN_OFF'},
        );
        expect((await call('GET', '/_control/actions')).$2, [
          {'subject': 'group', 'id': g['id'], 'action': 'TURN_ON'},
          {'subject': 'scene', 'id': s['id'], 'action': 'EXECUTE'},
          {'channelId': id, 'action': 'TURN_OFF'},
        ]);
      },
    );

    test('reset restores scenes and members', () async {
      final g = await grp('Hand-made switch group');
      await groupAction(g, 'TURN_ON');
      await call('POST', '/_control/reset');
      expect((await grp('Hand-made switch group'))['state'], g['state']);
    });

    test('scopes: GET needs _r and PATCH needs _ea', () async {
      final s = await scene('Hand-made idle scene');
      final g = await grp('Hand-made switch group');
      for (final (missing, kind) in [
        ('scenes_r', 'scenes'),
        ('channelgroups_r', 'channel-groups'),
      ]) {
        await startWith(all.where((x) => x != missing).toList());
        expect((await call('GET', '/api/3/$kind')).$1, 403);
      }
      await startWith(all.where((x) => x != 'scenes_ea').toList());
      expect(
        (await call(
          'PATCH',
          '/api/3/scenes/${s['id']}',
          body: {'action': 'EXECUTE'},
        )).$1,
        403,
      );
      await startWith(all.where((x) => x != 'channelgroups_ea').toList());
      expect(
        (await call(
          'PATCH',
          '/api/3/channel-groups/${g['id']}',
          body: {'action': 'TURN_ON'},
        )).$1,
        403,
      );
      final sw = await channelByFunction('POWERSWITCH', handmade: true);
      expect(
        (await call(
          'PATCH',
          '/api/3/channels/${sw['id']}',
          body: {'action': 'TURN_ON'},
        )).$1,
        202,
      );
    });
  });

  group('schedules', () {
    const base = [
      'channels_r',
      'channels_rw',
      'channels_ea',
      'locations_r',
      'scenes_r',
      'scenes_ea',
      'channelgroups_r',
      'channelgroups_ea',
      'schedules_r',
      'schedules_rw',
    ];
    const fakeOnly = [
      '_handmade',
      '_past',
      '_noFutureRun',
      '_deviceDisabled',
      '_putRejected',
    ];
    const withAll = 'include=subject,closestExecutions';

    Future<List<Map<String, dynamic>>> list([String q = withAll]) async {
      final (_, body) = await call('GET', '/api/3/schedules?$q');
      return (body as List).cast<Map<String, dynamic>>();
    }

    Future<Map<String, dynamic>> sched(String name) async => (await list())
        .firstWhere((s) => s['caption'] == 'Hand-made $name schedule');

    Future<List<Object?>> log() async =>
        ((await call('GET', '/_control/actions')).$2 as List)
            .where((a) => (a as Map)['subject'] == 'schedule')
            .toList();

    // The planned run moves with the clock.
    Map stable(Map s) => {...s}..remove('closestExecutions');

    Future<void> startWith(List<String> scopes) async {
      await cloud.close();
      cloud = await FakeSuplaCloud.start(token: _token, scopes: scopes);
    }

    Map<String, dynamic> putBody(Map<String, dynamic> s) => {
      'subjectType': s['subjectType'],
      'subjectId': s['subjectId'],
      'mode': 'daily',
      'config': [
        {
          'crontab': '0 8 * * *',
          'action': {'id': 60, 'param': null},
        },
      ],
    };

    setUp(() async => startWith(base));

    test('GET serves subject and closestExecutions only when asked', () async {
      final daily = await sched('daily');
      final (_, ch) = await call('GET', '/api/3/channels?include=state');
      final target = (ch as List).firstWhere(
        (c) => (c as Map)['id'] == daily['subjectId'],
      );
      expect(daily['subject'], target);
      final future = (daily['closestExecutions'] as Map)['future'] as List;
      final at = DateTime.parse((future.single as Map)['plannedTimestamp']);
      expect(at.difference(DateTime.now()).inMinutes, inInclusiveRange(58, 61));
      expect((daily['closestExecutions'] as Map)['past'], hasLength(1));
      expect(((await sched('off'))['subject'] as Map)['caption'], isNotNull);
      expect(
        ((await sched('expired'))['closestExecutions'] as Map)['future'],
        isEmpty,
      );
      expect(
        ((await sched('off'))['closestExecutions'] as Map)['future'],
        isEmpty,
      );
      for (final s in await list('')) {
        expect(s.containsKey('subject'), isFalse);
        expect(s.containsKey('closestExecutions'), isFalse);
      }
      for (final s in await list()) {
        for (final k in fakeOnly) {
          expect(s.containsKey(k), isFalse);
        }
      }
    });

    test('GET by id; an unknown id gives 404', () async {
      final daily = await sched('daily');
      final (status, one) = await call(
        'GET',
        '/api/3/schedules/${daily['id']}?$withAll',
      );
      expect(status, 200);
      expect(stable(one as Map), stable(daily));
      expect((await call('GET', '/api/3/schedules/9999')).$1, 404);
      final (_, plain) = await call('GET', '/api/3/schedules/${daily['id']}');
      expect((plain as Map).containsKey('subject'), isFalse);
    });

    test('PATCH enable turns schedules on and logs it', () async {
      final off = await sched('off');
      final (status, _) = await call(
        'PATCH',
        '/api/3/schedules',
        body: {
          'enable': [off['id'], 9999],
        },
      );
      expect(status, 204);
      expect((await sched('off'))['enabled'], isTrue);
      expect(await log(), [
        {'subject': 'schedule', 'id': off['id'], 'action': 'ENABLE'},
      ]);
    });

    test('PATCH keeps expired off and refuses a disabled device', () async {
      final expired = await sched('expired');
      final off = await sched('off');
      final blocked = await sched('blocked');
      expect(
        (await call(
          'PATCH',
          '/api/3/schedules',
          body: {
            'enable': [expired['id']],
          },
        )).$1,
        204,
      );
      expect((await sched('expired'))['enabled'], isFalse);
      expect(
        (await call(
          'PATCH',
          '/api/3/schedules',
          body: {
            'enable': [off['id'], blocked['id']],
          },
        )).$1,
        400,
      );
      expect((await sched('off'))['enabled'], isFalse);
      expect((await sched('blocked'))['enabled'], isFalse);
      expect(await log(), isEmpty);
    });

    test('PUT replaces the fields and resets the omitted ones', () async {
      final shutter = await sched('shutter');
      expect(shutter['dateEnd'], isNotNull);
      final body = {...putBody(shutter), 'caption': 'New', 'enabled': false};
      final (status, res) = await call(
        'PUT',
        '/api/3/schedules/${shutter['id']}',
        body: body,
      );
      expect(status, 200);
      final s = res as Map;
      expect(s['caption'], 'New');
      expect(s['mode'], 'daily');
      expect(s['config'], body['config']);
      expect(s['dateEnd'], isNull);
      expect(s['retry'], isTrue);
      expect(s['enabled'], isFalse);
      expect(
        DateTime.parse(s['dateStart'])
            .difference(DateTime.now())
            .inMinutes
            .abs(),
        lessThan(2),
      );
      for (final k in fakeOnly) {
        expect(s.containsKey(k), isFalse);
      }
      final stored = (await list()).firstWhere((x) => x['id'] == s['id']);
      expect(stored['caption'], 'New');
      expect(await log(), [
        {'subject': 'schedule', 'id': shutter['id'], 'action': 'DISABLE'},
      ]);
    });

    test('PUT keeps the given dates, retry and state', () async {
      final daily = await sched('daily');
      final body = {
        ...putBody(daily),
        'dateStart': '2026-02-01T00:00:00+00:00',
        'dateEnd': '2027-01-01T00:00:00+00:00',
        'retry': false,
      };
      final (_, res) = await call(
        'PUT',
        '/api/3/schedules/${daily['id']}',
        body: body,
      );
      expect((res as Map)['dateStart'], body['dateStart']);
      expect(res['dateEnd'], body['dateEnd']);
      expect(res['retry'], isFalse);
      expect(res['enabled'], isTrue);
      expect(await log(), isEmpty);
    });

    test('PUT refuses what the cloud refuses', () async {
      final daily = await sched('daily');
      final ok = putBody(daily);
      Future<int> put(Object? id, Map<String, dynamic> b) async =>
          (await call('PUT', '/api/3/schedules/$id', body: b)).$1;
      expect(await put(9999, ok), 404);
      for (final k in ['subjectType', 'subjectId', 'mode', 'config']) {
        expect(await put(daily['id'], {...ok}..remove(k)), 400, reason: k);
      }
      expect(await put(daily['id'], {...ok, 'config': []}), 400);
      expect(await put(daily['id'], {...ok, 'config': {}}), 400);
      expect(await put((await sched('rigid'))['id'], ok), 400);
      expect((await sched('daily'))['config'], daily['config']);
    });

    test('scopes: GET needs schedules_r, PATCH and PUT schedules_rw', () async {
      final daily = await sched('daily');
      await startWith(base.where((x) => x != 'schedules_r').toList());
      expect((await call('GET', '/api/3/schedules')).$1, 403);
      expect((await call('GET', '/api/3/schedules/${daily['id']}')).$1, 403);
      await startWith(base.where((x) => x != 'schedules_rw').toList());
      expect((await call('GET', '/api/3/schedules')).$1, 200);
      expect(
        (await call(
          'PATCH',
          '/api/3/schedules',
          body: {
            'enable': [daily['id']],
          },
        )).$1,
        403,
      );
      expect(
        (await call(
          'PUT',
          '/api/3/schedules/${daily['id']}',
          body: putBody(daily),
        )).$1,
        403,
      );
    });

    test('reset restores every schedule', () async {
      final before = await list();
      final off = await sched('off');
      await call(
        'PATCH',
        '/api/3/schedules',
        body: {
          'enable': [off['id']],
        },
      );
      final daily = await sched('daily');
      await call(
        'PUT',
        '/api/3/schedules/${daily['id']}',
        body: {...putBody(daily), 'caption': 'X', 'enabled': false},
      );
      await call('POST', '/_control/reset');
      expect((await list()).map(stable).toList(), before.map(stable).toList());
      expect(await log(), isEmpty);
    });
  });

  group('management reads', () {
    const scopes = {
      'iodevices': 'iodevices_r',
      'locations': 'locations_r',
      'client-apps': 'clientapps_r',
      'accessids': 'accessids_r',
      'users/current': 'account_r',
    };
    const all = [
      'channels_r',
      'locations_r',
      'iodevices_r',
      'clientapps_r',
      'accessids_r',
      'account_r',
    ];
    const includes = {
      'iodevices': 'channels,location,connected,state',
      'locations': 'iodevices,accessids',
      'client-apps': 'accessId,connected',
      'accessids': 'locations,clientApps,activeNow',
      'notifications': 'accessIds',
      'users/current': null,
    };

    Future<void> startWith(List<String> scopes, {String? dir}) async {
      await cloud.close();
      cloud = await FakeSuplaCloud.start(
        token: _token,
        scopes: scopes,
        fixturesDir: dir,
        email: 'a@b.c',
        password: 'secret',
      );
    }

    String withInclude(String route, [String? include]) {
      final value = include ?? includes[route];
      return '/api/3/$route${value == null ? '' : '?include=$value'}';
    }

    Future<List<Map<String, dynamic>>> items(String path) async {
      final (status, body) = await call('GET', path);
      expect(status, 200, reason: path);
      return (body as List).cast<Map<String, dynamic>>();
    }

    Future<List<Map<String, dynamic>>> list(String route) =>
        items(withInclude(route));

    Set<int> ids(Object? list) => {
      for (final e in (list as List).cast<Map>()) e['id'] as int,
    };

    Map<int, Map<String, dynamic>> byId(List<Map<String, dynamic>> list) => {
      for (final e in list) e['id'] as int: e,
    };

    Future<String> fixtures({Object? management}) async {
      final dir = Directory.systemTemp.createTempSync('fake_management');
      addTearDown(() => dir.deleteSync(recursive: true));
      final source = await FakeSuplaCloud.defaultFixturesDir();
      for (final f in Directory(source).listSync().whereType<File>()) {
        final name = f.uri.pathSegments.last;
        if (name != 'management.json') f.copySync('${dir.path}/$name');
      }
      if (management != null) {
        File('${dir.path}/management.json')
            .writeAsStringSync(jsonEncode(management));
      }
      return dir.path;
    }

    Future<Map<String, dynamic>> fixture() async {
      final dir = await FakeSuplaCloud.defaultFixturesDir();
      return jsonDecode(File('$dir/management.json').readAsStringSync())
          as Map<String, dynamic>;
    }

    setUp(() => startWith(all));

    test('each route serves its keys, the included ones when asked', () async {
      const basic = {
        'iodevices': [
          'id',
          'name',
          'enabled',
          'comment',
          'lastConnected',
          'lastIpv4',
          'regDate',
          'regIpv4',
          'softwareVersion',
        ],
        'locations': ['id', 'caption', 'enabled'],
        'client-apps': [
          'id',
          'name',
          'caption',
          'enabled',
          'lastAccessDate',
          'lastAccessIpv4',
          'regDate',
          'regIpv4',
        ],
        'accessids': [
          'id',
          'caption',
          'enabled',
          'activeFrom',
          'activeTo',
          'activeHours',
        ],
        'notifications': ['id', 'title', 'body'],
      };
      const included = {
        'iodevices': ['channels', 'location', 'connected'],
        'locations': ['ioDevices', 'accessIds'],
        'client-apps': ['accessId', 'connected'],
        'accessids': ['locations', 'clientApps', 'activeNow'],
        'notifications': ['accessIds'],
      };
      for (final route in basic.keys) {
        final full = await list(route);
        expect(full, isNotEmpty, reason: route);
        for (final e in full) {
          expect(
            e.keys,
            containsAll([...basic[route]!, ...included[route]!]),
            reason: route,
          );
          expect(e.keys, isNot(contains('password')), reason: route);
        }
        for (final e in await items('/api/3/$route')) {
          expect(e.keys, containsAll(basic[route]!), reason: route);
          for (final key in included[route]!) {
            expect(e.keys, isNot(contains(key)), reason: route);
          }
        }
      }
      for (final d in await list('iodevices')) {
        for (final c in (d['channels'] as List).cast<Map>()) {
          expect(
            c.keys,
            containsAll(['id', 'caption', 'functionId', 'locationId', 'state']),
          );
        }
      }
      for (final d in await items('/api/3/iodevices?include=channels')) {
        for (final c in (d['channels'] as List).cast<Map>()) {
          expect(c.keys, isNot(contains('state')));
        }
      }
      final (status, account) = await call('GET', '/api/3/users/current');
      expect(status, 200);
      expect(
        (account as Map).keys,
        containsAll([
          'email',
          'timezone',
          'locale',
          'ioDevicesRegistrationEnabled',
          'clientsRegistrationEnabled',
        ]),
      );
    });

    test('the fixture is made up and covers the empty cases', () async {
      final devices = await list('iodevices');
      final apps = await list('client-apps');
      final accessIds = await list('accessids');
      final notifications = await list('notifications');
      expect(apps, hasLength(2));
      expect(accessIds, hasLength(2));
      expect(notifications, hasLength(2));
      expect(accessIds.where((a) => a['activeHours'] != null), hasLength(1));
      expect(devices.where((d) => d['lastConnected'] == null), isNotEmpty);
      expect(
        [...devices, ...apps, ...accessIds].where((e) => e['enabled'] == false),
        isNotEmpty,
      );
      expect(accessIds.where((a) => a['caption'] == ''), isNotEmpty);
      expect(accessIds.where((a) => a['activeTo'] == null), isNotEmpty);
      for (final e in [...devices, ...apps]) {
        for (final key in ['regIpv4', 'lastIpv4', 'lastAccessIpv4']) {
          if (e[key] != null) expect(e[key], startsWith('192.0.2.'));
        }
      }
      final (_, account) = await call('GET', '/api/3/users/current');
      expect((account as Map)['email'], endsWith('@example.org'));
    });

    test(
      'a route without its scope is 403; notifications needs none',
      () async {
        for (final MapEntry(key: route, value: scope) in scopes.entries) {
          await startWith([...all]..remove(scope));
          expect(
            (await call('GET', withInclude(route))).$1,
            403,
            reason: route,
          );
        }
        await startWith([]);
        expect((await call('GET', withInclude('notifications'))).$1, 200);
      },
    );

    test('a webapp token is 401', () async {
      final (_, auth) = await call(
        'POST',
        '/api/webapp-auth',
        token: null,
        body: {'username': 'a@b.c', 'password': 'secret'},
      );
      final token = (auth as Map)['access_token'] as String;
      for (final route in includes.keys) {
        expect(
          (await call('GET', withInclude(route), token: token)).$1,
          401,
          reason: route,
        );
      }
    });

    test('an unknown include is 400, password included', () async {
      for (final route in includes.keys) {
        expect(
          (await call('GET', withInclude(route, 'nope'))).$1,
          400,
          reason: route,
        );
      }
      for (final route in ['locations', 'accessids']) {
        for (final include in ['password', '${includes[route]},password']) {
          expect(
            (await call('GET', withInclude(route, include))).$1,
            400,
            reason: route,
          );
        }
      }
    });

    test('channel ids and links resolve across the lists', () async {
      final devices = byId(await list('iodevices'));
      final locations = byId(await list('locations'));
      final apps = byId(await list('client-apps'));
      final accessIds = byId(await list('accessids'));
      for (final c in await items('/api/3/channels')) {
        expect(locations, contains(c['locationId']));
        expect(devices, contains(c['iodeviceId']));
      }
      for (final d in devices.values) {
        final location = locations[(d['location'] as Map)['id']]!;
        expect(ids(location['ioDevices']), contains(d['id']));
      }
      for (final l in locations.values) {
        for (final id in ids(l['ioDevices'])) {
          expect((devices[id]!['location'] as Map)['id'], l['id']);
        }
        for (final id in ids(l['accessIds'])) {
          expect(ids(accessIds[id]!['locations']), contains(l['id']));
        }
      }
      for (final app in apps.values) {
        final a = app['accessId'] as Map?;
        if (a != null) {
          expect(ids(accessIds[a['id']]!['clientApps']), contains(app['id']));
        }
      }
      for (final a in accessIds.values) {
        for (final id in ids(a['locations'])) {
          expect(ids(locations[id]!['accessIds']), contains(a['id']));
        }
        for (final id in ids(a['clientApps'])) {
          expect((apps[id]!['accessId'] as Map)['id'], a['id']);
        }
      }
      for (final n in await list('notifications')) {
        expect(n['accessIds'], isNotEmpty);
        expect(accessIds.keys, containsAll(ids(n['accessIds'])));
      }
      expect(apps.values.where((a) => a['accessId'] != null), isNotEmpty);
      expect(
        locations.values.where((l) => (l['accessIds'] as List).isNotEmpty),
        isNotEmpty,
      );
    });

    test('a location holds only the channels moved to it', () async {
      final devices = byId(await list('iodevices'));
      final held = {
        for (final l in await items('/api/3/locations?include=channels'))
          l['id']: ids(l['channels']),
      };
      final channels = await items('/api/3/channels');
      var inherited = 0;
      var moved = 0;
      for (final c in channels) {
        final own = (devices[c['iodeviceId']]!['location'] as Map)['id'];
        if (c['locationId'] == own) {
          inherited++;
          expect(held[c['locationId']], isNot(contains(c['id'])));
        } else {
          moved++;
          expect(held[c['locationId']], contains(c['id']));
        }
      }
      expect(inherited, isPositive);
      expect(moved, isPositive);
    });

    test('linked entries are named as in the cloud', () async {
      for (final l in await list('locations')) {
        for (final d in (l['ioDevices'] as List).cast<Map>()) {
          expect(d.keys, containsAll(['name', 'comment']));
          expect(d.keys, isNot(contains('caption')));
        }
      }
      for (final a in await list('accessids')) {
        for (final app in (a['clientApps'] as List).cast<Map>()) {
          expect(app.keys, containsAll(['name', 'caption']));
        }
      }
    });

    test('connected follows the offline control until reset', () async {
      Future<bool> connected(int id) async =>
          byId(await list('iodevices'))[id]!['connected'] as bool;

      expect(await connected(1), isTrue);
      await call('POST', '/_control/devices/1/offline');
      expect(await connected(1), isFalse);
      await call('POST', '/_control/reset');
      expect(await connected(1), isTrue);
    });

    test('users/current names the calling token without the token', () async {
      final (_, body) = await call('GET', '/api/3/users/current');
      final token = (body as Map)['accessToken'] as Map;
      expect(token['name'], isA<String>());
      expect(token['scope'], all.join(' '));
      expect(jsonEncode(body), isNot(contains(_token)));
    });

    test('a directory without the fixture has none of the items', () async {
      await startWith(all, dir: await fixtures());
      for (final route in includes.keys.where((r) => r != 'users/current')) {
        expect(await list(route), isEmpty, reason: route);
      }
      expect((await call('GET', '/api/3/users/current')).$1, 404);
    });

    test('details and links of ids not in the channels are left out', () async {
      final management = await fixture();
      final devices = (management['devices'] as List).cast<Map>();
      devices.firstWhere((d) => d['id'] == 1)['locationId'] = 999;
      devices.add({'id': 998, 'name': 'Gone'});
      (management['locations'] as List).add({
        'id': 999,
        'accessIds': [1],
      });
      await startWith(all, dir: await fixtures(management: management));
      final served = byId(await list('iodevices'));
      expect(served, isNot(contains(998)));
      final first = (await items('/api/3/channels'))
          .firstWhere((c) => c['iodeviceId'] == 1);
      expect((served[1]!['location'] as Map)['id'], first['locationId']);
      expect(ids(await list('locations')), isNot(contains(999)));
      for (final a in await list('accessids')) {
        expect(ids(a['locations']), isNot(contains(999)));
      }
    });
  });
}
