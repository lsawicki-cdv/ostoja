import 'dart:math';
import 'dart:typed_data';

import '../domain/entities/cloud_account.dart';
import '../domain/entities/live_identity.dart';
import '../domain/repositories/access_token_store.dart';
import '../domain/repositories/live_identity_store.dart';
import '../domain/repositories/live_registration.dart';
import 'decode_cloud_account.dart';

/// Registers this install as a client app for live values and keeps its
/// identity. Does nothing when the account's host is not one the user chose.
class RegisterLiveUpdates {
  RegisterLiveUpdates(
    this._registration,
    this._store,
    this._tokens, {
    Random? random,
  }) : _random = random ?? Random.secure();

  final LiveRegistration _registration;
  final LiveIdentityStore _store;
  final AccessTokenStore _tokens;
  final Random _random;

  Future<void> call(
    CloudAccount account,
    Uri signInServer,
    String email,
    String password,
  ) async {
    final host = account.baseUrl.host.toLowerCase();
    // The password must not reach a host the user did not choose.
    final allowed = sameCloud(signInServer, suplaCloud)
        ? isSuplaOrgHost(host)
        : host == signInServer.host.toLowerCase();
    if (!allowed) return;

    final identity = LiveIdentity(
      host: host,
      email: email,
      guid: _bytes(),
      authKey: _bytes(),
    );
    await _registration.register(
      identity,
      password,
      'Ostoja · ${await _tokens.installId()}',
    );
    await _store.saveIdentity(identity);
  }

  Uint8List _bytes() =>
      Uint8List.fromList(List.generate(16, (_) => _random.nextInt(256)));
}
