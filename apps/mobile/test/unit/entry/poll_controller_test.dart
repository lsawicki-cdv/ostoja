import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/poll_controller.dart';

void main() {
  late int calls;
  late bool failing;
  late PollController controller;

  Future<void> refresh() async {
    calls++;
    if (failing) {
      throw Exception('down');
    }
  }

  void setUpController() {
    calls = 0;
    failing = false;
    controller = PollController(refresh);
  }

  test('refreshes every 10 s while resumed and top route', () {
    fakeAsync((async) {
      setUpController();
      controller.onTopRoute();
      async.flushMicrotasks();
      expect(calls, 1);
      async.elapse(const Duration(seconds: 9));
      expect(calls, 1);
      async.elapse(const Duration(seconds: 1));
      expect(calls, 2);
      async.elapse(const Duration(seconds: 20));
      expect(calls, 4);
      controller.dispose();
    });
  });

  test('does not refresh while paused', () {
    fakeAsync((async) {
      setUpController();
      controller.onTopRoute();
      async.flushMicrotasks();
      controller.onPaused();
      async.elapse(const Duration(minutes: 1));
      expect(calls, 1);
      controller.dispose();
    });
  });

  test('does not refresh while covered by another route', () {
    fakeAsync((async) {
      setUpController();
      controller.onTopRoute();
      async.flushMicrotasks();
      controller.onCovered();
      async.elapse(const Duration(minutes: 1));
      expect(calls, 1);
      controller.dispose();
    });
  });

  test('does not refresh before the screen is the top route', () {
    fakeAsync((async) {
      setUpController();
      async.elapse(const Duration(minutes: 1));
      expect(calls, 0);
      controller.dispose();
    });
  });

  test('refreshes at once on resume', () {
    fakeAsync((async) {
      setUpController();
      controller.onTopRoute();
      controller.onPaused();
      async.flushMicrotasks();
      final before = calls;
      controller.onResumed();
      async.flushMicrotasks();
      expect(calls, before + 1);
      controller.dispose();
    });
  });

  test('refreshes at once when it becomes the top route again', () {
    fakeAsync((async) {
      setUpController();
      controller.onTopRoute();
      controller.onCovered();
      async.flushMicrotasks();
      final before = calls;
      controller.onTopRoute();
      async.flushMicrotasks();
      expect(calls, before + 1);
      controller.dispose();
    });
  });

  test('refreshNow refreshes at once and restarts the cadence', () {
    fakeAsync((async) {
      setUpController();
      controller.onTopRoute();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 6));
      controller.refreshNow();
      async.flushMicrotasks();
      expect(calls, 2);
      async.elapse(const Duration(seconds: 9));
      expect(calls, 2);
      async.elapse(const Duration(seconds: 1));
      expect(calls, 3);
      controller.dispose();
    });
  });

  test('backs off to 60 s after 3 errors and restores 10 s on success', () {
    fakeAsync((async) {
      setUpController();
      failing = true;
      controller.onTopRoute();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 20));
      expect(calls, 3);
      expect(controller.interval, const Duration(seconds: 60));
      async.elapse(const Duration(seconds: 59));
      expect(calls, 3);
      failing = false;
      async.elapse(const Duration(seconds: 1));
      expect(calls, 4);
      expect(controller.interval, const Duration(seconds: 10));
      async.elapse(const Duration(seconds: 10));
      expect(calls, 5);
      controller.dispose();
    });
  });

  test('two errors keep the 10 s interval', () {
    fakeAsync((async) {
      setUpController();
      failing = true;
      controller.onTopRoute();
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 10));
      expect(calls, 2);
      expect(controller.interval, const Duration(seconds: 10));
      controller.dispose();
    });
  });

  test('refreshNow during a refresh in flight runs again at once', () {
    fakeAsync((async) {
      calls = 0;
      final gate = Completer<void>();
      final c = PollController(() {
        calls++;
        return calls == 1 ? gate.future : Future.value();
      });
      c.onTopRoute();
      async.flushMicrotasks();
      expect(calls, 1);
      unawaited(c.refreshNow());
      async.flushMicrotasks();
      expect(calls, 1);
      gate.complete();
      async.flushMicrotasks();
      expect(calls, 2);
      async.elapse(const Duration(seconds: 9));
      expect(calls, 2);
      async.elapse(const Duration(seconds: 1));
      expect(calls, 3);
      c.dispose();
    });
  });

  group('tab visibility', () {
    test('with shown false, route and resume events do not refresh', () {
      fakeAsync((async) {
        calls = 0;
        controller = PollController(refresh, shown: false);
        controller.onTopRoute();
        controller.onPaused();
        controller.onResumed();
        async.elapse(const Duration(minutes: 1));
        expect(calls, 0);
        controller.dispose();
      });
    });

    test('onTabShown refreshes at once when resumed and on top', () {
      fakeAsync((async) {
        calls = 0;
        controller = PollController(refresh, shown: false);
        controller.onTopRoute();
        controller.onTabShown();
        async.flushMicrotasks();
        expect(calls, 1);
        async.elapse(const Duration(seconds: 10));
        expect(calls, 2);
        controller.dispose();
      });
    });

    test('onTabShown does not refresh while covered', () {
      fakeAsync((async) {
        calls = 0;
        controller = PollController(refresh, shown: false);
        controller.onTabShown();
        async.flushMicrotasks();
        expect(calls, 0);
        controller.dispose();
      });
    });

    test('onTabHidden cancels the timer', () {
      fakeAsync((async) {
        setUpController();
        controller.onTopRoute();
        async.flushMicrotasks();
        controller.onTabHidden();
        async.elapse(const Duration(minutes: 1));
        expect(calls, 1);
        controller.onTopRoute();
        async.flushMicrotasks();
        expect(calls, 1);
        controller.dispose();
      });
    });
  });
}
