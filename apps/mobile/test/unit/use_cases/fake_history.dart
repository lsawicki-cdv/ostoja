import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/repositories/history_store.dart';
import 'package:ostoja_mobile/domain/repositories/measurement_log_repository.dart';

class FakeHistoryStore implements HistoryStore {
  final files = <int, List<HistorySample>>{};
  final writes = <(int, List<HistorySample>)>[];
  final retained = <Set<int>>[];
  Object? readError;
  Object? writeError;
  var cleared = false;

  @override
  Future<List<HistorySample>?> read(int id, ChannelFunction function) async {
    if (readError != null) throw readError!;
    return files[id];
  }

  @override
  Future<void> write(
    int id,
    ChannelFunction function,
    List<HistorySample> samples,
  ) async {
    writes.add((id, samples));
    if (writeError != null) throw writeError!;
    if (samples.isEmpty) {
      files.remove(id);
    } else {
      files[id] = samples;
    }
  }

  @override
  Future<void> retain(Set<int> ids) async {
    retained.add(ids);
    files.removeWhere((id, _) => !ids.contains(id));
  }

  @override
  Future<void> clear() async {
    cleared = true;
    files.clear();
  }
}

class FakeMeasurementLogs implements MeasurementLogRepository {
  List<HistorySample> rows = [];
  Object? error;
  final calls = <(int, ChannelFunction, int)>[];

  @override
  Future<List<HistorySample>> measurementLogs(
    int channelId,
    ChannelFunction function, {
    required int afterTimestamp,
  }) async {
    calls.add((channelId, function, afterTimestamp));
    if (error != null) throw error!;
    return rows;
  }
}
