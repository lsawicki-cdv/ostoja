import 'linked_item.dart';

/// A location as the management views show it; a channel's room is `Location`.
class ManagedLocation {
  const ManagedLocation({
    required this.id,
    required this.enabled,
    this.caption,
    this.devices = const [],
    this.accessIds = const [],
    this.channels = const [],
  });

  final int id;
  final String? caption;
  final bool enabled;
  final List<LinkedItem> devices;
  final List<LinkedItem> accessIds;
  final List<LinkedChannel> channels;

  String? get shownName => firstNonBlank(caption);
}
