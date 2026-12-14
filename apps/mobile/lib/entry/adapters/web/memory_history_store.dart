import '../../../domain/entities/channel_function.dart';
import '../../../domain/entities/history.dart';
import '../../../domain/repositories/history_store.dart';

/// Keeps history in memory for the session; [clear] closes the instance, so
/// later writes do nothing.
class MemoryHistoryStore implements HistoryStore {
  final _entries =
      <int, ({ChannelFunction function, List<HistorySample> samples})>{};
  bool _closed = false;

  @override
  Future<List<HistorySample>?> read(
    int channelId,
    ChannelFunction function,
  ) async {
    final entry = _entries[channelId];
    return entry != null && entry.function == function ? entry.samples : null;
  }

  @override
  Future<void> write(
    int channelId,
    ChannelFunction function,
    List<HistorySample> samples,
  ) async {
    if (_closed) return;
    if (samples.isEmpty) {
      _entries.remove(channelId);
    } else {
      _entries[channelId] = (function: function, samples: List.of(samples));
    }
  }

  @override
  Future<void> retain(Set<int> channelIds) async {
    if (_closed) return;
    _entries.removeWhere((id, _) => !channelIds.contains(id));
  }

  @override
  Future<void> clear() async {
    _closed = true;
    _entries.clear();
  }
}
