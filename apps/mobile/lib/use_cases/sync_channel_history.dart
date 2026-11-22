import 'dart:math';

import '../domain/entities/channel_function.dart';
import '../domain/entities/history.dart';
import '../domain/repositories/history_store.dart';
import '../domain/repositories/measurement_log_repository.dart';
import 'read_stored_history.dart';

/// Downloads the log rows newer than [stored] and keeps the merged history.
class SyncChannelHistory {
  const SyncChannelHistory(this._logs, this._store, this._now);

  final MeasurementLogRepository _logs;
  final HistoryStore _store;
  final DateTime Function() _now;

  static const _logInterval = 600;

  /// [stored] is what `ReadStoredHistory` returned, sorted by time. A failed
  /// fetch rethrows its domain error and writes nothing.
  Future<List<HistorySample>> call(
    int channelId,
    ChannelFunction function,
    List<HistorySample> stored,
  ) async {
    final now = _now();
    final nowSecs = now.millisecondsSinceEpoch ~/ 1000;
    final cutoff = historyCutoff(now);
    final newest = stored.isEmpty ? null : stored.last.at;
    if (newest != null && nowSecs - newest < _logInterval) return stored;

    final fetched = await _logs.measurementLogs(
      channelId,
      function,
      afterTimestamp: newest == null ? cutoff : max(newest, cutoff),
    );
    // A row from the future would freeze later syncs (threat H4).
    final merged = [
      for (final s in [...stored, ...fetched])
        if (s.at >= cutoff && s.at <= nowSecs + _logInterval) s,
    ];
    try {
      await _store.write(channelId, function, merged);
    } catch (_) {
      // The next visit downloads these rows again.
    }
    return merged;
  }
}
