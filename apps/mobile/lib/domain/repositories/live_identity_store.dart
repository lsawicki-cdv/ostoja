import '../entities/live_identity.dart';

abstract interface class LiveIdentityStore {
  Future<LiveIdentity?> loadIdentity();

  Future<void> saveIdentity(LiveIdentity identity);

  Future<void> clearIdentity();
}
