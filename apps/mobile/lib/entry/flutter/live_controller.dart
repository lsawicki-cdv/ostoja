import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../domain/entities/channel_function.dart';
import '../../domain/entities/cloud_account.dart';
import '../../domain/entities/live_coverage.dart';
import '../../domain/entities/live_event.dart';
import 'channels/channel_list_controller.dart';

/// Keeps one live-values subscription for the signed-in session and slows
/// the list's poll while pushed values cover every channel.
///
/// Call [bindLifecycle] once; tests call the `on*` methods directly.
class LiveController {
  LiveController({
    required this.list,
    required this.account,
    required this.watch,
  }) {
    list.addListener(_onList);
  }

  static const _firstDelay = Duration(seconds: 2);
  static const _maxDelay = Duration(seconds: 60);

  final ChannelListController list;
  final CloudAccount account;
  final Stream<LiveEvent> Function(CloudAccount, Map<int, ChannelFunction>)
  watch;

  AppLifecycleListener? _lifecycle;
  StreamSubscription<LiveEvent>? _sub;
  Timer? _timer;
  Duration _delay = _firstDelay;
  Map<int, ChannelFunction>? _subscribed;
  bool _resumed = true;
  bool _connected = false;
  // The stream said not to retry, or ended: off until the process restarts.
  bool _off = false;
  bool _disposed = false;

  void bindLifecycle() {
    _lifecycle ??= AppLifecycleListener(onResume: onResumed, onPause: onPaused);
  }

  void onResumed() {
    _resumed = true;
    _onList();
  }

  void onPaused() {
    _resumed = false;
    _cancel();
  }

  Map<int, ChannelFunction>? _functions() => list.channels == null
      ? null
      : {for (final c in list.channels!) c.id: c.function};

  void _onList() {
    final fns = _functions();
    if (fns == null || _disposed || !_resumed || _off) return;
    // Back-off pending: the timer subscribes with the latest channels.
    if (_timer != null) return;
    final current = _subscribed;
    if (current == null) {
      _subscribe(fns);
    } else if (!mapEquals(current, fns)) {
      _cancel();
      _subscribe(fns);
    }
    _updateSlow();
  }

  void _subscribe(Map<int, ChannelFunction> fns) {
    _subscribed = fns;
    _sub = watch(
      account,
      fns,
    ).listen(_onEvent, onError: (Object _) => _onDone(), onDone: _onDone);
  }

  void _onEvent(LiveEvent event) {
    switch (event) {
      case LiveConnected():
        _connected = true;
        _delay = _firstDelay;
        _updateSlow();
      case LiveValues(:final values):
        list.applyLive(values);
      case LiveStopped(:final retry):
        final fns = _subscribed;
        _cancel();
        if (retry && fns != null) {
          _timer = Timer(_delay, () {
            _timer = null;
            _onList();
          });
          _delay = Duration(
            seconds: min(_delay.inSeconds * 2, _maxDelay.inSeconds),
          );
        } else {
          _off = true;
        }
    }
  }

  // A stream that errors or ends without a LiveStopped has nothing to retry.
  void _onDone() {
    _cancel();
    _off = true;
  }

  void _updateSlow() {
    final channels = list.channels;
    list.poll.slow =
        _connected &&
        channels != null &&
        channels.every((c) => isLiveCovered(c.function));
  }

  void _cancel() {
    _timer?.cancel();
    _timer = null;
    unawaited(_sub?.cancel());
    _sub = null;
    _subscribed = null;
    _connected = false;
    list.poll.slow = false;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    list.removeListener(_onList);
    _cancel();
    _lifecycle?.dispose();
  }
}
