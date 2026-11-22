import '../entities/channel_function.dart';
import '../entities/history.dart';

/// History kept on the phone. One instance belongs to one signed-in session.
abstract interface class HistoryStore {
  /// The stored samples, or null when there is no usable file for the channel
  /// (missing, unreadable, or written for another function).
  Future<List<HistorySample>?> read(int channelId, ChannelFunction function);

  /// Replaces the channel's samples; an empty list deletes its file.
  Future<void> write(
    int channelId,
    ChannelFunction function,
    List<HistorySample> samples,
  );

  /// Deletes the files of channels not in [channelIds].
  Future<void> retain(Set<int> channelIds);

  /// Deletes all stored history and closes the instance: later writes are
  /// ignored, so a sync still running at sign-out leaves nothing behind.
  Future<void> clear();
}
