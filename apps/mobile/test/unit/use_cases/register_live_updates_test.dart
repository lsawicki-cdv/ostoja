import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/register_live_updates.dart';

import 'fake_live.dart';

CloudAccount _account(String host) =>
    CloudAccount(baseUrl: Uri.parse('https://$host'), token: 't');

void main() {
  late FakeLiveRegistration registration;
  late FakeLiveIdentityStore store;
  late RegisterLiveUpdates register;

  setUp(() {
    registration = FakeLiveRegistration();
    store = FakeLiveIdentityStore();
    register = RegisterLiveUpdates(registration, store, FakeInstallStore());
  });

  test('registers for a supla.org account on the default server', () async {
    await register(_account('svrX.supla.org'), suplaCloud, 'a@b.c', 'pw');
    expect(registration.calls, hasLength(1));
    expect(registration.calls.single.password, 'pw');
    expect(store.saves, 1);
  });

  test('does nothing for a foreign host on the default server', () async {
    await register(_account('evil.example'), suplaCloud, 'a@b.c', 'pw');
    expect(registration.calls, isEmpty);
    expect(store.saves, 0);
  });

  test('other server: exact host registers, another host does not', () async {
    final server = Uri.parse('https://my.host');
    await register(_account('my.host'), server, 'a@b.c', 'pw');
    expect(registration.calls, hasLength(1));
    await register(_account('other.host'), server, 'a@b.c', 'pw');
    expect(registration.calls, hasLength(1));
    expect(store.saves, 1);
  });

  test('identity holds host and e-mail; secrets are 16 random bytes', () async {
    await register(_account('svrX.supla.org'), suplaCloud, 'a@b.c', 'pw');
    await register(_account('svrX.supla.org'), suplaCloud, 'a@b.c', 'pw');
    final a = registration.calls[0].identity;
    final b = registration.calls[1].identity;
    expect(a.host, 'svrx.supla.org');
    expect(a.email, 'a@b.c');
    expect(a.guid, hasLength(16));
    expect(a.authKey, hasLength(16));
    expect(a.guid, isNot(b.guid));
    expect(a.authKey, isNot(b.authKey));
  });

  test('uses the injected Random', () async {
    register = RegisterLiveUpdates(
      registration,
      store,
      FakeInstallStore(),
      random: Random(1),
    );
    await register(_account('svrX.supla.org'), suplaCloud, 'a@b.c', 'pw');
    final expected = Random(1);
    final guid = List.generate(16, (_) => expected.nextInt(256));
    expect(registration.calls.single.identity.guid, guid);
  });

  test('client name is Ostoja · installId', () async {
    await register(_account('svrX.supla.org'), suplaCloud, 'a@b.c', 'pw');
    expect(registration.calls.single.name, 'Ostoja · a1b2c3d4');
  });

  test('saves only after register completes', () async {
    registration.onRegister = () async => expect(store.saves, 0);
    await register(_account('svrX.supla.org'), suplaCloud, 'a@b.c', 'pw');
    expect(store.saves, 1);
    expect(store.identity, same(registration.calls.single.identity));
  });

  test('LiveRefused saves nothing and is rethrown', () async {
    registration.error = const LiveRefused(1);
    await expectLater(
      register(_account('svrX.supla.org'), suplaCloud, 'a@b.c', 'pw'),
      throwsA(isA<LiveRefused>()),
    );
    expect(store.saves, 0);
  });

  test('a failing save is rethrown after register', () async {
    store.saveError = StateError('disk');
    await expectLater(
      register(_account('svrX.supla.org'), suplaCloud, 'a@b.c', 'pw'),
      throwsStateError,
    );
    expect(registration.calls, hasLength(1));
  });
}
