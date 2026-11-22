import '../domain/entities/channel_function.dart';
import '../domain/entities/history.dart';
import '../domain/repositories/history_store.dart';

const historyWindow = Duration(days: 30);

/// Stored history of a channel from the last 30 days. Makes no request.
class ReadStoredHistory {
  const ReadStoredHistory(this._store, this._now);

  final HistoryStore _store;
  final DateTime Function() _now;

  Future<List<HistorySample>> call(
    int channelId,
    ChannelFunction function,
  ) async {
    final cutoff = historyCutoff(_now());
    try {
      final stored = await _store.read(channelId, function);
      return [
        for (final s in stored ?? const <HistorySample>[])
          if (s.at >= cutoff) s,
      ];
    } catch (_) {
      return const [];
    }
  }
}

/// Unix seconds of the oldest sample kept at [now].
int historyCutoff(DateTime now) =>
    now.millisecondsSinceEpoch ~/ 1000 - historyWindow.inSeconds;
