import 'linked_item.dart';

class CloudNotification {
  const CloudNotification({
    required this.id,
    this.title,
    this.body,
    this.recipients = const [],
  });

  final int id;
  final String? title;
  final String? body;

  /// Access identifiers.
  final List<LinkedItem> recipients;

  String? get shownName => firstNonBlank(title, body);
}
