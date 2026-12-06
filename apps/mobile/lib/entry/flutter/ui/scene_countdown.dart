import 'package:flutter/scheduler.dart';
import 'package:flutter/material.dart';

/// "Running · m:ss left" for a running scene, counted down from [left] by one
/// ticker. A new [left] (each poll) restarts the count; at zero it reads
/// "Finishing…" until the next poll. A null [left] reads "Running".
class SceneCountdown extends StatefulWidget {
  const SceneCountdown({super.key, required this.left});

  final Duration? left;

  @override
  State<SceneCountdown> createState() => _SceneCountdownState();
}

class _SceneCountdownState extends State<SceneCountdown>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _elapsed = Duration.zero;

  @override
  void initState() {
    super.initState();
    _restart();
  }

  @override
  void didUpdateWidget(SceneCountdown old) {
    super.didUpdateWidget(old);
    if (old.left != widget.left) _restart();
  }

  void _restart() {
    _elapsed = Duration.zero;
    if (_ticker.isActive) _ticker.stop();
    if (widget.left != null) _ticker.start();
  }

  void _tick(Duration elapsed) {
    final before = _seconds;
    _elapsed = elapsed;
    final after = _seconds;
    if (after <= 0) _ticker.stop();
    if (before != after) setState(() {});
  }

  /// Whole seconds left, rounded up, never below zero.
  int get _seconds {
    final rest = widget.left! - _elapsed;
    return rest <= Duration.zero ? 0 : (rest.inMilliseconds + 999) ~/ 1000;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.left == null) return const Text('Running');
    final s = _seconds;
    if (s == 0) return const Text('Finishing…');
    final ss = (s % 60).toString().padLeft(2, '0');
    return Text('Running · ${s ~/ 60}:$ss left');
  }
}
