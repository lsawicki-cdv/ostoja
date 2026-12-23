import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_list_controller.dart';

void main() {
  late int loads;
  late List<String> answer;
  late DomainError? error;
  late Completer<List<String>>? gate;
  late List<String> unauthorized;

  setUp(() {
    loads = 0;
    answer = ['a'];
    error = null;
    gate = null;
    unauthorized = [];
  });

  Future<List<String>> load() async {
    loads++;
    if (gate != null) return gate!.future;
    if (error != null) throw error!;
    return answer;
  }

  ManageListController<String> build({List<String>? initial}) =>
      ManageListController<String>(
        load: load,
        onUnauthorized: unauthorized.add,
        initial: initial,
      );

  test('loads once on top, then every 60 s, not while covered or paused', () {
    fakeAsync((async) {
      final controller = build();
      async.elapse(const Duration(minutes: 5));
      expect(loads, 0);
      expect(controller.items, isNull);
      expect(controller.loaded, isFalse);

      controller.poll.onTopRoute();
      async.flushMicrotasks();
      expect(loads, 1);
      expect(controller.items, ['a']);
      expect(controller.loaded, isTrue);
      async.elapse(const Duration(seconds: 59));
      expect(loads, 1);
      async.elapse(const Duration(seconds: 1));
      expect(loads, 2);

      controller.poll.onCovered();
      async.elapse(const Duration(minutes: 5));
      expect(loads, 2);
      controller.poll.onTopRoute();
      async.flushMicrotasks();
      expect(loads, 3);

      controller.poll.onPaused();
      async.elapse(const Duration(minutes: 5));
      expect(loads, 3);
      controller.poll.onResumed();
      async.flushMicrotasks();
      expect(loads, 4);
      controller.dispose();
    });
  });

  test('the initial items show before the first load, not as loaded', () {
    fakeAsync((async) {
      final controller = build(initial: ['old']);
      expect(controller.items, ['old']);
      expect(controller.loaded, isFalse);
      var notified = 0;
      controller.addListener(() => notified++);
      controller.refresh();
      async.flushMicrotasks();
      expect(controller.items, ['a']);
      expect(controller.loaded, isTrue);
      expect(notified, 1);
      controller.dispose();
    });
  });

  test('a failed load sets the banner and keeps the items', () {
    fakeAsync((async) {
      final controller = build(initial: ['old']);
      var notified = 0;
      controller.addListener(() => notified++);

      error = const NotReachable('x');
      controller.refresh();
      async.flushMicrotasks();
      expect(controller.banner, cannotReachBanner);
      expect(controller.items, ['old']);
      expect(controller.loaded, isFalse);
      expect(notified, 1);

      error = null;
      controller.refresh();
      async.flushMicrotasks();
      expect(controller.banner, isNull);

      error = const ServerError('x');
      controller.refresh();
      async.flushMicrotasks();
      expect(controller.banner, serverErrorBanner);
      expect(controller.items, ['a']);
      expect(controller.loaded, isTrue);
      expect(unauthorized, isEmpty);
      controller.dispose();
    });
  });

  test('Unauthorized stops the poll and signs out once', () {
    fakeAsync((async) {
      final controller = build();
      error = const Unauthorized('token revoked');
      controller.poll.onTopRoute();
      async.elapse(const Duration(minutes: 5));
      expect(loads, 1);
      expect(unauthorized, ['token revoked']);
      controller.dispose();
    });
  });

  for (final late in <String, void Function(Completer<List<String>>)>{
    'answer': (c) => c.complete(['late']),
    'error': (c) => c.completeError(const NotReachable('x')),
    'refusal': (c) => c.completeError(const Unauthorized('late')),
  }.entries) {
    test('a late ${late.key} after dispose changes nothing', () {
      fakeAsync((async) {
        final controller = build(initial: ['old']);
        var notified = 0;
        controller.addListener(() => notified++);
        gate = Completer();
        controller.poll.onTopRoute();
        controller.dispose();
        late.value(gate!);
        async.elapse(const Duration(minutes: 5));
        expect(controller.items, ['old']);
        expect(controller.loaded, isFalse);
        expect(controller.banner, isNull);
        expect(notified, 0);
        expect(unauthorized, isEmpty);
        expect(loads, 1);
      });
    });
  }
}
