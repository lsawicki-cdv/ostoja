import '../entities/channel_function.dart';
import '../entities/history.dart';

abstract interface class MeasurementLogRepository {
  /// Log rows of channel [channelId] newer than [afterTimestamp] (Unix
  /// seconds), in ascending time order. Which values are read depends on
  /// [function]; a row without any value is dropped.
  Future<List<HistorySample>> measurementLogs(
    int channelId,
    ChannelFunction function, {
    required int afterTimestamp,
  });
}
