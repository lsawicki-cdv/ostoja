import 'linked_item.dart';

/// A null field means the cloud gave no usable value.
class AccessId {
  const AccessId({
    required this.id,
    required this.enabled,
    this.caption,
    this.activeNow,
    this.activeFrom,
    this.activeTo,
    this.activeHours,
    this.locations = const [],
    this.clientApps = const [],
  });

  final int id;
  final String? caption;
  final bool enabled;
  final bool? activeNow;
  final DateTime? activeFrom;
  final DateTime? activeTo;

  /// Weekday to hours.
  final Map<int, List<int>>? activeHours;
  final List<LinkedItem> locations;
  final List<LinkedItem> clientApps;

  String? get shownName => firstNonBlank(caption);
}
