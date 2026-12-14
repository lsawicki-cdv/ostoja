import 'dart:typed_data';

/// What the phone keeps to log in to the cloud's live-data connection.
final class LiveIdentity {
  LiveIdentity({
    required this.host,
    required this.email,
    required Uint8List guid,
    required Uint8List authKey,
  }) : guid = Uint8List.fromList(guid),
       authKey = Uint8List.fromList(authKey) {
    if (guid.length != 16) throw ArgumentError('guid must be 16 bytes');
    if (authKey.length != 16) throw ArgumentError('authKey must be 16 bytes');
  }

  /// The SRPC host it was registered on.
  final String host;
  final String email;
  final Uint8List guid;
  final Uint8List authKey;

  /// Shows nothing it holds.
  @override
  String toString() => 'LiveIdentity';
}
