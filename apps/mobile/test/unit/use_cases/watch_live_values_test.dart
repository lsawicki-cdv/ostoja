import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/live_event.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';
import 'package:ostoja_mobile/use_cases/watch_live_values.dart';

import 'fake_live.dart';

LiveIdentity _identity(String host) => LiveIdentity(
  host: host,
  email: 'a@b.c',
  guid: Uint8List(16),
  authKey: Uint8List(16),
);

final _account = CloudAccount(
  baseUrl: Uri.parse('https://svrX.supla.org'),
  token: 't',
);

void main() {
  test('no identity: empty stream, source not called', () async {
    final source = FakeLiveChannelSource();
    final store = FakeLiveIdentityStore();
    final watch = WatchLiveValues(store, source, FakeInstallStore());
    expect(await watch(_account, {}).toList(), isEmpty);
    expect(source.calls, isEmpty);
  });

  test('identity for another host is cleared, stream empty', () async {
    final source = FakeLiveChannelSource();
    final store = FakeLiveIdentityStore(_identity('other.host'));
    final watch = WatchLiveValues(store, source, FakeInstallStore());
    expect(await watch(_account, {}).toList(), isEmpty);
    expect(store.clears, 1);
    expect(store.identity, isNull);
    expect(source.calls, isEmpty);
  });

  test(
    'matching identity: the source stream with name and functions',
    () async {
      final source = FakeLiveChannelSource();
      final id = _identity('svrX.supla.org');
      final store = FakeLiveIdentityStore(id);
      final watch = WatchLiveValues(store, source, FakeInstallStore());
      final fns = {1: ChannelFunction.powerSwitch};
      final events = watch(_account, fns).toList();
      await pumpEventQueue();
      source.stream.add(const LiveConnected());
      await source.stream.close();
      expect((await events).single, isA<LiveConnected>());
      expect(source.calls.single.identity, same(id));
      expect(source.calls.single.name, 'Ostoja · a1b2c3d4');
      expect(source.calls.single.fns, fns);
      expect(store.clears, 0);
    },
  );
}
