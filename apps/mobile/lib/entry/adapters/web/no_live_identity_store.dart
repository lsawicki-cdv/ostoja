import '../../../domain/entities/live_identity.dart';
import '../../../domain/repositories/live_identity_store.dart';

/// The web build has no live updates, so there is never an identity to keep.
class NoLiveIdentityStore implements LiveIdentityStore {
  @override
  Future<LiveIdentity?> loadIdentity() async => null;

  @override
  Future<void> saveIdentity(LiveIdentity identity) async {}

  @override
  Future<void> clearIdentity() async {}
}
