import 'channel_function.dart';

/// A related item as another item's answer names it.
class LinkedItem {
  const LinkedItem({required this.id, this.caption});

  final int id;
  final String? caption;
}

class LinkedChannel {
  const LinkedChannel({required this.id, required this.function, this.caption});

  final int id;
  final String? caption;
  final ChannelFunction function;
}

/// The first of the two that is not blank, trimmed.
String? firstNonBlank(String? first, [String? second]) {
  for (final value in [first, second]) {
    final text = value?.trim();
    if (text != null && text.isNotEmpty) return text;
  }
  return null;
}
