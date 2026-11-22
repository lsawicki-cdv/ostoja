import '../domain/entities/channel.dart';
import '../domain/repositories/history_store.dart';
import 'read_stored_history.dart';

/// Keeps stored history only for loaded channels that have a history kind,
/// and only the last 30 days of it.
class PruneHistory {
  const PruneHistory(this._store);

  final HistoryStore _store;

  Future<void> call(List<Channel> channels, DateTime now) async {
    final kept = [
      for (final c in channels)
        if (c.function.historyKind != null) c,
    ];
    final cutoff = historyCutoff(now);
    await _store.retain({for (final c in kept) c.id});
    for (final c in kept) {
      final stored = await _store.read(c.id, c.function);
      if (stored == null) {
        // Unreadable (other function or version, corrupt) must not outlive 30 days.
        await _store.write(c.id, c.function, const []);
        continue;
      }
      final recent = [
        for (final s in stored)
          if (s.at >= cutoff) s,
      ];
      if (recent.length != stored.length) {
        await _store.write(c.id, c.function, recent);
      }
    }
  }
}
