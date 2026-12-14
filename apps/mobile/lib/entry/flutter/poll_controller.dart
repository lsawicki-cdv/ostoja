import 'dart:async';

import 'package:flutter/widgets.dart';

/// Runs [refresh] every 10 s while the app is resumed and the screen is the
/// top route. After 3 consecutive errors, or while [slow], it runs every 60 s.
///
/// Register it as a `RouteAware` with the app's `RouteObserver`, and call
/// [bindLifecycle] once; tests call the `on*` methods directly. Polling starts
/// only after `didPush`/[onTopRoute].
class PollController implements RouteAware {
  /// [shown] false keeps a tab silent until [onTabShown].
  PollController(this._refresh, {this._shown = true});

  static const _normal = Duration(seconds: 10);
  static const _backoff = Duration(seconds: 60);
  static const _failuresBeforeBackoff = 3;

  final Future<void> Function() _refresh;
  AppLifecycleListener? _lifecycle;
  Timer? _timer;
  bool _resumed = true;
  bool _top = false;
  bool _shown;
  bool _running = false;
  bool _queued = false;
  bool _disposed = false;
  int _failures = 0;

  bool _slow = false;

  /// True while pushed values keep the screen fresh: the cadence is 60 s.
  /// Setting it false refreshes at once, if the poll is active.
  set slow(bool value) {
    if (_slow == value) return;
    _slow = value;
    if (!value) _startIfActive();
  }

  Duration get interval =>
      _slow || _failures >= _failuresBeforeBackoff ? _backoff : _normal;

  bool get _active => _resumed && _top && _shown && !_disposed;

  void bindLifecycle() {
    _lifecycle ??= AppLifecycleListener(onResume: onResumed, onPause: onPaused);
  }

  void onResumed() {
    _resumed = true;
    _startIfActive();
  }

  void onPaused() {
    _resumed = false;
    _timer?.cancel();
  }

  void onTopRoute() {
    _top = true;
    _startIfActive();
  }

  void onCovered() {
    _top = false;
    _timer?.cancel();
  }

  void onTabShown() {
    _shown = true;
    _startIfActive();
  }

  void onTabHidden() {
    _shown = false;
    _timer?.cancel();
  }

  /// Refreshes at once (also after an action) and restarts the cadence.
  Future<void> refreshNow() => _run();

  void _startIfActive() {
    if (_active) {
      unawaited(_run());
    }
  }

  Future<void> _run() async {
    if (_disposed) {
      return;
    }
    if (_running) {
      _queued = true;
      return;
    }
    _running = true;
    _timer?.cancel();
    try {
      await _refresh();
      _failures = 0;
    } on Exception {
      _failures++;
    } finally {
      _running = false;
    }
    if (_disposed) {
      return;
    }
    if (_queued) {
      _queued = false;
      if (_active) {
        return _run();
      }
    }
    if (_active) {
      _timer = Timer(interval, () => unawaited(_run()));
    }
  }

  @override
  void didPush() => onTopRoute();

  @override
  void didPopNext() => onTopRoute();

  @override
  void didPushNext() => onCovered();

  @override
  void didPop() => onCovered();

  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _lifecycle?.dispose();
  }
}
