import 'linked_item.dart';

/// A null field means the cloud gave no usable value.
class ClientApp {
  const ClientApp({
    required this.id,
    required this.enabled,
    this.name,
    this.caption,
    this.connected,
    this.softwareVersion,
    this.lastAccess,
    this.lastIp,
    this.registered,
    this.registrationIp,
    this.accessId,
  });

  final int id;
  final String? name;
  final String? caption;
  final bool enabled;
  final bool? connected;
  final String? softwareVersion;
  final DateTime? lastAccess;
  final String? lastIp;
  final DateTime? registered;
  final String? registrationIp;
  final LinkedItem? accessId;

  String? get shownName => firstNonBlank(caption, name);
}
