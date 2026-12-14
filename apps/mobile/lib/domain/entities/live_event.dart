import 'channel_state.dart';

sealed class LiveEvent {
  const LiveEvent();
}

final class LiveConnected extends LiveEvent {
  const LiveConnected();
}

/// Fresh values by channel id.
final class LiveValues extends LiveEvent {
  const LiveValues(this.values);

  final Map<int, ({ChannelState state, bool online})> values;
}

/// The last event of a stream; [retry] says whether trying again can help.
final class LiveStopped extends LiveEvent {
  const LiveStopped(this.error, {required this.retry});

  final Object error;
  final bool retry;
}
