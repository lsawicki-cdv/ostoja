import 'dart:async';

import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/live_event.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/domain/repositories/live_channel_source.dart';
import 'package:ostoja_mobile/domain/repositories/live_identity_store.dart';
import 'package:ostoja_mobile/domain/repositories/live_registration.dart';

class FakeLiveRegistration implements LiveRegistration {
  Object? error;
  final calls = <({LiveIdentity identity, String password, String name})>[];
  Future<void> Function()? onRegister;

  @override
  Future<void> register(
    LiveIdentity identity,
    String password,
    String clientName,
  ) async {
    calls.add((identity: identity, password: password, name: clientName));
    await onRegister?.call();
    if (error != null) throw error!;
  }
}

class FakeLiveIdentityStore implements LiveIdentityStore {
  FakeLiveIdentityStore([this.identity]);

  LiveIdentity? identity;
  Object? saveError;
  int saves = 0;
  int clears = 0;
  int loads = 0;

  @override
  Future<LiveIdentity?> loadIdentity() async {
    loads++;
    return identity;
  }

  @override
  Future<void> saveIdentity(LiveIdentity i) async {
    saves++;
    if (saveError != null) throw saveError!;
    identity = i;
  }

  @override
  Future<void> clearIdentity() async {
    clears++;
    identity = null;
  }
}

class FakeLiveChannelSource implements LiveChannelSource {
  final stream = StreamController<LiveEvent>();
  final calls =
      <({LiveIdentity identity, String name, Map<int, ChannelFunction> fns})>[];

  @override
  Stream<LiveEvent> watch(
    LiveIdentity identity,
    String clientName,
    Map<int, ChannelFunction> functions,
  ) {
    calls.add((identity: identity, name: clientName, fns: functions));
    return stream.stream;
  }
}

class FakeInstallStore implements AccessTokenStore {
  @override
  Future<CloudAccount?> load() async => null;
  @override
  Future<void> save(CloudAccount account) async {}
  @override
  Future<void> clear() async {}
  @override
  Future<String> installId() async => 'a1b2c3d4';
}
