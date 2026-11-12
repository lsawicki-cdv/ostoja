import 'pending_tracker.dart';

/// Texts the channel tile and the thermostat screen share.
String formatTemperature(double? celsius) =>
    celsius == null ? 'unknown' : '${celsius.toStringAsFixed(1)} °C';

/// The text for a pending action; null when nothing is pending.
String? pendingText(PendingStatus? status) => switch (status) {
  PendingStatus.pending => 'pending',
  PendingStatus.notConfirmed => 'Not confirmed by the device',
  null => null,
};
