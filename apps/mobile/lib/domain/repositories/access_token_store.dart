import '../entities/cloud_account.dart';

abstract interface class AccessTokenStore {
  Future<CloudAccount?> load();
  Future<void> save(CloudAccount account);
  Future<void> clear();
}
