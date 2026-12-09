import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';

void main() {
  late List<http.BaseRequest> seen;
  late List<String> bodies;

  /// [replies] are answered in order; the last one repeats.
  SuplaCloudRestClient clientFor(
    List<(int, Object)> replies, {
    Duration? timeout,
    Object? error,
  }) {
    seen = [];
    bodies = [];
    return SuplaCloudRestClient(
      CloudAccount(baseUrl: Uri.parse('https://cloud.test'), token: 't'),
      timeout: timeout ?? const Duration(seconds: 10),
      httpClient: MockClient((request) async {
        final i = seen.length < replies.length
            ? seen.length
            : replies.length - 1;
        seen.add(request);
        bodies.add(request.body);
        if (error != null) throw error;
        final (status, reply) = replies[i];
        return http.Response(
          reply is String ? reply : jsonEncode(reply),
          status,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
  }

  final future = DateTime.now().toUtc().add(const Duration(days: 2));
  final later = DateTime.now().toUtc().add(const Duration(days: 4));
  final past = DateTime.now().toUtc().subtract(const Duration(days: 2));
  final older = DateTime.now().toUtc().subtract(const Duration(days: 4));

  Map<String, Object?> schedule({
    Object? id = 7,
    Object? enabled = true,
    Object? subjectId = 3,
    String subjectType = 'channel',
    String mode = 'daily',
    Map<String, Object?>? extra,
  }) => {
    'id': id,
    'caption': 'Morning',
    'enabled': enabled,
    'subjectType': subjectType,
    'subjectId': subjectId,
    'mode': mode,
    'subject': {'caption': 'Gate', 'functionId': 20},
    'closestExecutions': {'future': [], 'past': []},
    ...?extra,
  };

  const noLonger = 'This schedule no longer exists.';
  const listPath =
      'https://cloud.test/api/3/schedules?include=subject,closestExecutions';

  group('list', () {
    test('requests the path and maps a schedule', () async {
      final c = clientFor([
        (200, [schedule()]),
      ]);
      final s = (await c.cloudSchedules.listSchedules()).single;
      expect(seen.single.method, 'GET');
      expect(seen.single.url.toString(), listPath);
      expect(s.id, 7);
      expect(s.caption, 'Morning');
      expect(s.enabled, isTrue);
      expect(s.mode, CloudScheduleMode.daily);
      expect(s.target.kind, ScheduleTargetKind.channel);
      expect(s.target.id, 3);
      expect(s.target.caption, 'Gate');
      expect(s.target.function, ChannelFunction.fromId(20));
      expect(s.nextRun, isNull);
      expect(s.lastRunFailed, isFalse);
    });

    test('maps the three target kinds and drops another', () async {
      final c = clientFor([
        (
          200,
          [
            schedule(id: 1, subjectType: 'channel'),
            schedule(id: 2, subjectType: 'channelGroup'),
            schedule(id: 3, subjectType: 'scene'),
            schedule(id: 4, subjectType: 'direct'),
          ],
        ),
      ]);
      final list = await c.cloudSchedules.listSchedules();
      expect(list.map((s) => s.target.kind), [
        ScheduleTargetKind.channel,
        ScheduleTargetKind.group,
        ScheduleTargetKind.scene,
      ]);
      expect(list[2].target.function, isNull);
    });

    test('a missing subject leaves caption and function null', () async {
      final c = clientFor([
        (
          200,
          [
            schedule(extra: {'subject': null}),
          ],
        ),
      ]);
      final s = (await c.cloudSchedules.listSchedules()).single;
      expect(s.target.caption, isNull);
      expect(s.target.function, isNull);
    });

    test('maps mode, another value is unknown', () async {
      final c = clientFor([
        (
          200,
          [
            schedule(id: 1, mode: 'once'),
            schedule(id: 2, mode: 'minutely'),
            schedule(id: 3, mode: 'crontab'),
            schedule(id: 4, mode: 'weird'),
          ],
        ),
      ]);
      expect((await c.cloudSchedules.listSchedules()).map((s) => s.mode), [
        CloudScheduleMode.once,
        CloudScheduleMode.minutely,
        CloudScheduleMode.crontab,
        CloudScheduleMode.unknown,
      ]);
    });

    test('drops a non-bool enabled and non-int ids', () async {
      final c = clientFor([
        (
          200,
          [
            schedule(enabled: 'yes'),
            schedule(enabled: null),
            schedule(id: '7'),
            schedule(subjectId: 'x'),
            schedule(id: 8),
          ],
        ),
      ]);
      expect((await c.cloudSchedules.listSchedules()).map((s) => s.id), [8]);
    });

    test('nextRun is the earliest future run, ISO or Unix seconds', () async {
      final seconds = later.millisecondsSinceEpoch ~/ 1000;
      final c = clientFor([
        (
          200,
          [
            schedule(
              id: 1,
              extra: {
                'closestExecutions': {
                  'future': [
                    {'plannedTimestamp': later.toIso8601String()},
                    {'plannedTimestamp': future.toIso8601String()},
                    {'plannedTimestamp': 'garbage'},
                    {'plannedTimestamp': null},
                    {'plannedTimestamp': past.toIso8601String()},
                    'x',
                  ],
                  'past': [],
                },
              },
            ),
            schedule(
              id: 2,
              extra: {
                'closestExecutions': {
                  'future': [
                    {'plannedTimestamp': seconds},
                  ],
                  'past': [],
                },
              },
            ),
          ],
        ),
      ]);
      final list = await c.cloudSchedules.listSchedules();
      expect(
        list[0].nextRun!.millisecondsSinceEpoch,
        closeTo(future.millisecondsSinceEpoch, 1000),
      );
      expect(list[1].nextRun!.millisecondsSinceEpoch, seconds * 1000);
    });

    test('lastRunFailed comes from the newest past row', () async {
      Map<String, Object?> withPast(List<Map<String, Object?>> rows) =>
          schedule(
            extra: {
              'closestExecutions': {'future': [], 'past': rows},
            },
          );
      final c = clientFor([
        (
          200,
          [
            withPast([
              {'plannedTimestamp': older.toIso8601String(), 'failed': false},
              {'plannedTimestamp': past.toIso8601String(), 'failed': true},
            ]),
            withPast([
              {'plannedTimestamp': past.toIso8601String(), 'failed': false},
              {'plannedTimestamp': older.toIso8601String(), 'failed': true},
            ]),
            withPast([
              {'plannedTimestamp': past.toIso8601String(), 'failed': null},
            ]),
            withPast([
              {'plannedTimestamp': past.toIso8601String()},
            ]),
          ],
        ),
      ]);
      final list = await c.cloudSchedules.listSchedules();
      expect(list.map((s) => s.lastRunFailed), [true, false, false, false]);
    });

    test('a body that is not a list or not JSON is ServerError', () async {
      await expectLater(
        clientFor([
          (200, {'a': 1}),
        ]).cloudSchedules.listSchedules(),
        throwsA(isA<ServerError>()),
      );
      await expectLater(
        clientFor([(200, '<html>')]).cloudSchedules.listSchedules(),
        throwsA(isA<ServerError>()),
      );
    });
  });

  group('one', () {
    test('requests the path and parses like the list', () async {
      final c = clientFor([(200, schedule())]);
      final s = await c.cloudSchedules.schedule(7);
      expect(
        seen.single.url.toString(),
        'https://cloud.test/api/3/schedules/7?include=subject,closestExecutions',
      );
      expect(s.id, 7);
      expect(s.target.caption, 'Gate');
    });

    test('a non-object or a dropped entry is ServerError', () async {
      await expectLater(
        clientFor([(200, <Object>[])]).cloudSchedules.schedule(7),
        throwsA(isA<ServerError>()),
      );
      await expectLater(
        clientFor([(200, schedule(enabled: 'yes'))]).cloudSchedules.schedule(7),
        throwsA(isA<ServerError>()),
      );
    });

    test('404 says the schedule no longer exists', () async {
      await expectLater(
        clientFor([(404, '')]).cloudSchedules.schedule(7),
        throwsA(
          isA<ActionRejected>().having((e) => e.message, 'message', noLonger),
        ),
      );
    });
  });

  group('enable', () {
    test('PATCHes exactly the enable list', () async {
      final c = clientFor([(204, '')]);
      await c.cloudSchedules.enable(7);
      expect(seen.single.method, 'PATCH');
      expect(seen.single.url.toString(), 'https://cloud.test/api/3/schedules');
      expect(bodies.single, '{"enable":[7]}');
    });

    test('400 says the cloud refused to turn it on', () async {
      await expectLater(
        clientFor([(400, '')]).cloudSchedules.enable(7),
        throwsA(
          isA<ActionRejected>().having(
            (e) => e.message,
            'message',
            'The cloud refused to turn it on.',
          ),
        ),
      );
    });
  });

  group('disable', () {
    Map<String, Object?> full({Object? enabled = true}) => {
      'id': 7,
      'enabled': enabled,
      'subjectType': 'channel',
      'subjectId': 3,
      'mode': 'daily',
      'config': [
        {
          'crontab': 'TZ=UTC 0 8 * * *',
          'executions': [
            {
              'action': {
                'id': 80,
                'param': {'percentage': 40},
              },
            },
          ],
        },
      ],
      'dateStart': '2026-01-01T00:00:00+00:00',
      'dateEnd': null,
      'caption': 'Morning',
      'retry': true,
      'userId': 5,
      'nextCalculationDate': 'x',
    };

    const refused =
        'The cloud refused to change this schedule. Turn it off in Supla Cloud.';

    test('an off schedule sends nothing more', () async {
      final c = clientFor([(200, full(enabled: false))]);
      await c.cloudSchedules.disable(7);
      expect(seen.single.method, 'GET');
      expect(
        seen.single.url.toString(),
        'https://cloud.test/api/3/schedules/7',
      );
    });

    test('PUTs the eight keys unchanged plus enabled false', () async {
      final read = full();
      final c = clientFor([(200, read), (200, read)]);
      await c.cloudSchedules.disable(7);
      expect(seen.map((r) => r.method), ['GET', 'PUT']);
      expect(seen[1].url.toString(), 'https://cloud.test/api/3/schedules/7');
      expect(jsonDecode(bodies[1]), {
        for (final k in [
          'subjectType',
          'subjectId',
          'mode',
          'config',
          'dateStart',
          'dateEnd',
          'caption',
          'retry',
        ])
          k: read[k],
        'enabled': false,
      });
    });

    test('a missing optional key is sent as null', () async {
      final read = full()
        ..remove('dateEnd')
        ..remove('retry');
      final c = clientFor([(200, read), (200, read)]);
      await c.cloudSchedules.disable(7);
      final sent = jsonDecode(bodies[1]) as Map;
      expect(sent.containsKey('dateEnd'), isTrue);
      expect(sent['dateEnd'], isNull);
      expect(sent['retry'], isNull);
    });

    test('a copy without a required key sends no PUT', () async {
      for (final key in ['subjectType', 'subjectId', 'mode', 'config']) {
        final c = clientFor([(200, full()..remove(key))]);
        await expectLater(
          c.cloudSchedules.disable(7),
          throwsA(isA<ServerError>()),
        );
        expect(seen.map((r) => r.method), ['GET']);
      }
    });

    test(
      'a PUT 400 or 409 gives the turn-off-in-Supla-Cloud message',
      () async {
        for (final status in [400, 409]) {
          final c = clientFor([(200, full()), (status, '')]);
          await expectLater(
            c.cloudSchedules.disable(7),
            throwsA(
              isA<ActionRejected>().having(
                (e) => e.message,
                'message',
                refused,
              ),
            ),
          );
        }
      },
    );

    test('404 on the read or on the PUT says it no longer exists', () async {
      for (final replies in [
        [(404, '')],
        [(200, full()), (404, '')],
      ]) {
        await expectLater(
          clientFor(replies).cloudSchedules.disable(7),
          throwsA(
            isA<ActionRejected>().having((e) => e.message, 'message', noLonger),
          ),
        );
      }
    });
  });

  group('common', () {
    test('401 and 403 give Unauthorized on every call', () async {
      for (final status in [401, 403]) {
        for (final call in <Future<void> Function(SuplaCloudRestClient)>[
          (c) => c.cloudSchedules.listSchedules(),
          (c) => c.cloudSchedules.schedule(7),
          (c) => c.cloudSchedules.enable(7),
          (c) => c.cloudSchedules.disable(7),
        ]) {
          await expectLater(
            call(clientFor([(status, '')])),
            throwsA(isA<Unauthorized>()),
          );
        }
      }
    });

    test('503 gives ServerError', () async {
      await expectLater(
        clientFor([(503, '')]).cloudSchedules.enable(7),
        throwsA(isA<ServerError>()),
      );
      await expectLater(
        clientFor([(503, '')]).cloudSchedules.listSchedules(),
        throwsA(isA<ServerError>()),
      );
    });

    test('a timeout gives NotReachable', () async {
      final c = clientFor(
        [(200, '[]')],
        timeout: const Duration(milliseconds: 10),
        error: TimeoutException('slow'),
      );
      await expectLater(
        c.cloudSchedules.listSchedules(),
        throwsA(isA<NotReachable>()),
      );
    });
  });
}
