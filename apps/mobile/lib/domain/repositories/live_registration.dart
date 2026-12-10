import '../entities/live_identity.dart';

abstract interface class LiveRegistration {
  /// Completes on a successful register result; throws `LiveRefused`,
  /// `LiveProtocolError` or `NotReachable`. Closes the connection either way.
  Future<void> register(
    LiveIdentity identity,
    String password,
    String clientName,
  );
}
