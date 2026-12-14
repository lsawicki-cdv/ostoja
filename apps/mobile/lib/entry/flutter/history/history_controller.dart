import 'package:flutter/foundation.dart';

import '../../../domain/entities/channel_function.dart';
import '../../../domain/entities/history.dart';
import '../../../domain/errors/errors.dart';
import '../../../use_cases/build_history_chart.dart';
import '../../../use_cases/read_stored_history.dart';
import '../../../use_cases/sync_channel_history.dart';
import '../channel_texts.dart';

/// State of one history screen: the stored samples first, then the synced
/// ones. The caller owns it and must dispose it.
class HistoryController extends ChangeNotifier {
  HistoryController({
    required this.channelId,
    required this.function,
    required this._read,
    required this._sync,
    required this._build,
    required this._now,
    required this.onCovered,
    required this.onUnauthorized,
  });

  final int channelId;
  final ChannelFunction function;
  final ReadStoredHistory _read;
  final SyncChannelHistory _sync;
  final BuildHistoryChart _build;
  final DateTime Function() _now;

  /// Called before [onUnauthorized], as the list controller does, so polling
  /// stops covering for this screen.
  final void Function() onCovered;

  /// Called with the reason when the cloud rejects the token.
  final void Function(String reason) onUnauthorized;

  List<HistorySample> _samples = const [];
  HistoryRange _range = HistoryRange.day;
  HistorySeries _series = HistorySeries.temperature;
  HistoryChart? _chart;
  late DateTime _builtAt = _now();
  bool _loading = false;
  String? _banner;
  bool _disposed = false;

  /// The time of the last chart build, so the axis ends where the data does.
  DateTime get now => _builtAt;

  List<HistorySample> get samples => _samples;

  HistoryRange get range => _range;
  set range(HistoryRange value) {
    _range = value;
    _rebuild();
  }

  HistorySeries get series => _series;
  set series(HistorySeries value) {
    _series = value;
    _rebuild();
  }

  /// Null until the stored samples are read.
  HistoryChart? get chart => _chart;

  /// True while nothing is stored and the sync runs.
  bool get loading => _loading;

  /// Banner text for a failed sync; null when none.
  String? get banner => _banner;

  /// Reads the stored samples, then syncs once. Errors end up in [banner].
  Future<void> start() async {
    final kind = function.historyKind;
    if (kind == null) return;
    final stored = await _read(channelId, function);
    if (_disposed) return;
    _samples = stored;
    _loading = stored.isEmpty;
    _rebuild();
    List<HistorySample>? synced;
    DomainError? failure;
    try {
      synced = await _sync(channelId, function, stored);
    } on DomainError catch (e) {
      failure = e;
    }
    if (_disposed) return;
    _loading = false;
    if (synced != null) _samples = synced;
    if (failure != null) _handle(failure);
    _rebuild();
  }

  void _handle(DomainError e) {
    switch (e) {
      case Unauthorized():
        onCovered();
        onUnauthorized(e.message);
      case NotReachable():
        _banner = cannotReachBanner;
      case ServerError():
        _banner = serverErrorBanner;
      case ActionRejected() ||
          Conflict() ||
          LiveRefused() ||
          LiveProtocolError():
        break; // Not raised by reads; the switch must be exhaustive.
    }
  }

  void _rebuild() {
    final kind = function.historyKind;
    if (kind != null) {
      _builtAt = _now();
      _chart = _build(_samples, kind, _range, series: _series, now: _builtAt);
    }
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
