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
    final latest = nowSecs + _logInterval;
    // A stored row from the future must not hide newer ones (threat H4).
    final past = stored.where((s) => s.at <= latest).toList();
    final newest = past.isEmpty ? null : past.last.at;
    if (newest != null && nowSecs - newest < _logInterval) return past;

    final fetched = await _logs.measurementLogs(
      channelId,
      function,
      afterTimestamp: newest == null ? cutoff : max(newest, cutoff),
    );
    final merged = [
      for (final s in [...past, ...fetched])
        if (s.at >= cutoff && s.at <= latest) s,
    ];
    try {
      await _store.write(channelId, function, merged);
    } catch (_) {
      // The next visit downloads these rows again.
    }
    return merged;
  }
}
