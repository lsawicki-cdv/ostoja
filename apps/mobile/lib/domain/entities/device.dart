import 'linked_item.dart';

/// A null field means the cloud gave no usable value.
class Device {
  const Device({
    required this.id,
    required this.enabled,
    this.name,
    this.comment,
    this.connected,
    this.softwareVersion,
    this.lastConnected,
    this.lastIp,
    this.registered,
    this.registrationIp,
    this.location,
    this.channels = const [],
    this.wifiSignal,
    this.wifiRssi,
  });

  final int id;
  final String? name;

  /// The user's own name for the device.
  final String? comment;
  final bool enabled;
  final bool? connected;
  final String? softwareVersion;
  final DateTime? lastConnected;
  final String? lastIp;
  final DateTime? registered;
  final String? registrationIp;
  final LinkedItem? location;
  final List<LinkedChannel> channels;

  /// 0-100.
  final int? wifiSignal;

  /// dBm.
  final int? wifiRssi;

  String? get shownName => firstNonBlank(comment, name);
}
