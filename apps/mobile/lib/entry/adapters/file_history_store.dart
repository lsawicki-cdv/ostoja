import 'dart:convert';
import 'dart:io';

import '../../domain/entities/channel_function.dart';
import '../../domain/entities/history.dart';
import '../../domain/repositories/history_store.dart';

/// Keeps one JSON file per channel under `<base>/history/`. Operations run one
/// at a time; [clear] closes the instance, so later writes do nothing.
class FileHistoryStore implements HistoryStore {
  FileHistoryStore(Directory base)
    : _dir = Directory('${base.path}${Platform.pathSeparator}history');

  static const _version = 1;

  final Directory _dir;
  Future<void> _last = Future.value();
  bool _closed = false;

  Future<T> _enqueue<T>(Future<T> Function() op) {
    final result = _last.then((_) => op());
    _last = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  File _file(int channelId) =>
      File('${_dir.path}${Platform.pathSeparator}$channelId.json');

  @override
  Future<List<HistorySample>?> read(int channelId, ChannelFunction function) =>
      _enqueue(() async {
        try {
          final json = jsonDecode(await _file(channelId).readAsString());
          if (json is! Map ||
              json['v'] != _version ||
              json['function'] != function.id) {
            return null;
          }
          return [
            for (final row in json['samples'] as List)
              HistorySample(
                at: (row as List)[0] as int,
                temperature: (row[1] as num?)?.toDouble(),
                humidity: (row[2] as num?)?.toDouble(),
                total: (row[3] as num?)?.toDouble(),
              ),
          ];
        } catch (_) {
          return null;
        }
      });

  @override
  Future<void> write(
    int channelId,
    ChannelFunction function,
    List<HistorySample> samples,
  ) => _enqueue(() async {
    if (_closed) return;
    final file = _file(channelId);
    if (samples.isEmpty) {
      if (file.existsSync()) await file.delete();
      return;
    }
    await _dir.create(recursive: true);
    final temp = File('${file.path}.tmp');
    await temp.writeAsString(
      jsonEncode({
        'v': _version,
        'function': function.id,
        'samples': [
          for (final s in samples) [s.at, s.temperature, s.humidity, s.total],
        ],
      }),
      flush: true,
    );
    await temp.rename(file.path);
  });

  @override
  Future<void> retain(Set<int> channelIds) => _enqueue(() async {
    if (_closed || !_dir.existsSync()) return;
    final keep = {for (final id in channelIds) '$id.json'};
    await for (final entry in _dir.list()) {
      if (entry is File && !keep.contains(entry.uri.pathSegments.last)) {
        await entry.delete();
      }
    }
  });

  @override
  Future<void> clear() {
    _closed = true;
    return _enqueue(() async {
      if (_dir.existsSync()) await _dir.delete(recursive: true);
    });
  }
}
