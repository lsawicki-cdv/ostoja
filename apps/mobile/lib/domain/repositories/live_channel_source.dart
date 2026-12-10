import '../entities/channel_function.dart';
import '../entities/live_event.dart';
import '../entities/live_identity.dart';

abstract interface class LiveChannelSource {
  /// One connection per subscription, closed when it is cancelled. The stream
  /// ends after a [LiveStopped].
  Stream<LiveEvent> watch(
    LiveIdentity identity,
    String clientName,
    Map<int, ChannelFunction> functions,
  );
}
