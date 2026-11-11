import '../entities/cloud_account.dart';

abstract interface class CloudAccountVerifier {
  /// Returns the scopes the token grants.
  Future<Set<String>> verify(CloudAccount account);
}
