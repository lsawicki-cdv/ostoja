import '../entities/cloud_account.dart';

abstract interface class AccessTokenStore {
  Future<CloudAccount?> load();
  Future<void> save(CloudAccount account);
  Future<void> clear();

  /// A random 8-hex-character id, created on first use and kept after [clear].
  Future<String> installId();
}
