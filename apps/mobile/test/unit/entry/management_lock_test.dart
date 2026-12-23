import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';
import 'package:ostoja_mobile/entry/flutter/management/management_lock.dart';

import '../use_cases/fake_password_sign_in.dart';

final _account = CloudAccount(
  baseUrl: Uri.parse('https://svr1.supla.org'),
  token: 'pat-token',
);

/// A client whose requests can be held back.
class _Client extends FakePasswordSignIn {
  _Client(String webapp, this.signInGate, this.revokeGate)
    : super(
        session: WebappSession(
          baseUrl: Uri.parse('https://svr1.supla.org'),
          token: webapp,
          expiresIn: const Duration(seconds: 1200),
        ),
        token: 'unused',
      );

  final Future<void>? signInGate;
  final Future<void>? revokeGate;

  @override
  Future<WebappSession> signIn(
    Uri server,
    String email,
    String password,
  ) async {
    await signInGate;
    return super.signIn(server, email, password);
  }

  @override
  Future<void> revoke(WebappSession session) async {
    await revokeGate;
    return super.revoke(session);
  }
}

/// A lock over fake clients and a clock moved by the test.
class _Harness {
  _Harness([this.async]) {
    lock = ManagementLock(
      account: _account,
      signInFactory: _newClient,
      onUnauthorized: reasons.add,
      now: () => DateTime(2026).add(async?.elapsed ?? Duration.zero).add(skew),
    );
    lock.addListener(() => notified++);
  }

  final FakeAsync? async;
  late final ManagementLock lock;
  final clients = <_Client>[];
  final reasons = <String>[];
  int notified = 0;

  /// Time that passes without timers firing, as when the phone sleeps.
  Duration skew = Duration.zero;

  /// Applied to the clients made from now on.
  Future<void>? signInGate;
  Future<void>? revokeGate;
  Object? signInError;
  Object? revokeError;

  _Client _newClient() {
    final client = _Client('webapp-${clients.length}', signInGate, revokeGate)
      ..signInError = signInError
      ..revokeError = revokeError;
    clients.add(client);
    return client;
  }

  Future<WebappSession?> unlock() => lock.unlock('user@example.test', 'secret');

  List<String> get revoked => [for (final c in clients) ...c.revoked];

  bool get allClosed => clients.every((c) => c.closes == 1);

  int get revokeCalls =>
      clients.expand((c) => c.calls).where((c) => c == 'revoke').length;
}

void main() {
  test('unlock keeps and returns the session and notifies', () async {
    final h = _Harness();
    expect(h.lock.host, 'svr1.supla.org');
    expect(h.lock.session, isNull);

    final session = await h.unlock();

    expect(session!.token, 'webapp-0');
    expect(h.lock.session, same(session));
    expect(h.notified, 1);
    expect(h.revoked, isEmpty);
    expect(h.allClosed, isTrue);
    h.lock.dispose();
  });

  test('locks 60 s before the expiry, counted from before the request', () {
    fakeAsync((async) {
      final h = _Harness(async)
        ..signInGate = Future.delayed(const Duration(seconds: 5));
      unawaited(h.unlock());
      async.elapse(const Duration(seconds: 1139));
      expect(h.lock.session, isNotNull);
      expect(h.revoked, isEmpty);
      expect(h.notified, 1);

      async.elapse(const Duration(seconds: 1));

      expect(h.lock.session, isNull);
      expect(h.revoked, ['webapp-0']);
      expect(h.notified, 2);
      expect(h.allClosed, isTrue);
      h.lock.dispose();
    });
  });

  test('a session past the deadline is gone before the timer fires', () {
    fakeAsync((async) {
      final h = _Harness(async);
      unawaited(h.unlock());
      async.flushMicrotasks();
      // So that the two sessions' timers fire at different times.
      async.elapse(const Duration(seconds: 10));
      h.skew = const Duration(seconds: 1140);
      expect(h.lock.session, isNull);

      unawaited(h.unlock());
      async.flushMicrotasks();
      expect(h.revoked, ['webapp-0']);
      // Past the old timer's time, short of the new one's.
      async.elapse(const Duration(seconds: 1139));

      expect(h.lock.session?.token, 'webapp-1');
      expect(h.revoked, ['webapp-0']);
      expect(h.allClosed, isTrue);
      h.lock.dispose();
    });
  });

  test('lock drops the session before the revoke request ends', () async {
    final h = _Harness();
    await h.unlock();
    final gate = Completer<void>();
    h.revokeGate = gate.future;

    h.lock.lock();

    expect(h.lock.session, isNull);
    expect(h.notified, 2);
    expect(h.revoked, isEmpty);
    gate.complete();
    await pumpEventQueue();
    expect(h.revoked, ['webapp-0']);
    expect(h.allClosed, isTrue);
    h.lock.dispose();
  });

  test('lock ignores a failing revoke', () async {
    final h = _Harness();
    await h.unlock();
    h.revokeError = const NotReachable('offline');

    h.lock.lock();
    await pumpEventQueue();

    expect(h.revokeCalls, 1);
    expect(h.lock.session, isNull);
    expect(h.allClosed, isTrue);
    h.lock.dispose();
  });

  test('lock sends nothing when locked', () async {
    final h = _Harness();

    h.lock.lock();
    await pumpEventQueue();

    expect(h.clients, isEmpty);
    expect(h.notified, 0);
    h.lock.dispose();
  });

  test('dispose revokes the session, stops the timer and is silent', () {
    fakeAsync((async) {
      final h = _Harness(async);
      unawaited(h.unlock());
      async.flushMicrotasks();

      h.lock.dispose();
      async.flushMicrotasks();

      expect(h.revoked, ['webapp-0']);
      expect(h.notified, 1);
      expect(async.pendingTimers, isEmpty);
      expect(h.allClosed, isTrue);
    });
  });

  test('a session that arrives after dispose is revoked, not kept', () {
    fakeAsync((async) {
      final gate = Completer<void>();
      final h = _Harness(async)..signInGate = gate.future;
      WebappSession? result;
      var done = false;
      unawaited(
        h.unlock().then((session) {
          result = session;
          done = true;
        }),
      );
      h.lock.dispose();

      gate.complete();
      async.flushMicrotasks();

      expect(done, isTrue);
      expect(result, isNull);
      expect(h.lock.session, isNull);
      expect(h.revoked, ['webapp-0']);
      expect(h.notified, 0);
      expect(async.pendingTimers, isEmpty);
      expect(h.allClosed, isTrue);
    });
  });

  test('Unauthorized is reported once and rethrown', () async {
    final h = _Harness()..signInError = const Unauthorized('token refused');

    await expectLater(h.unlock(), throwsA(isA<Unauthorized>()));

    expect(h.reasons, ['token refused']);
    expect(h.lock.session, isNull);
    expect(h.notified, 0);
    expect(h.allClosed, isTrue);
    h.lock.dispose();
  });

  test('Unauthorized after dispose is rethrown but not reported', () async {
    final gate = Completer<void>();
    final h = _Harness()
      ..signInGate = gate.future
      ..signInError = const Unauthorized('token refused');
    final failed = expectLater(h.unlock(), throwsA(isA<Unauthorized>()));
    h.lock.dispose();

    gate.complete();
    await failed;

    expect(h.reasons, isEmpty);
    expect(h.allClosed, isTrue);
  });

  test('other errors are rethrown and leave it locked', () async {
    for (final error in <Object>[
      const NotReachable('offline'),
      const SignInRefused(SignInRefusal.wrongCredentials),
      const WrongAccount(),
    ]) {
      final h = _Harness()..signInError = error;

      await expectLater(h.unlock(), throwsA(same(error)));

      expect(h.reasons, isEmpty);
      expect(h.lock.session, isNull);
      expect(h.allClosed, isTrue);
      h.lock.dispose();
    }
  });
}
