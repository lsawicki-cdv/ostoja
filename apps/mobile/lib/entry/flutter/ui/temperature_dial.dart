import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../channel_texts.dart';

/// The step of the − and + buttons and the screen-reader actions, in °C;
/// dragging uses [dialSnapStep].
const temperatureStep = 0.1;

/// Dragging and tapping the dial snap to this many °C.
const dialSnapStep = 0.5;
const _start = 3 * math.pi / 4; // bottom left, clockwise in screen angles
const _sweep = 3 * math.pi / 2;
const _tau = 2 * math.pi;

typedef TemperatureRange = ({double min, double max});

double _tenths(double x) => (x * 10).round() / 10;

/// The nearest multiple of [step] to [celsius], to one decimal, kept inside
/// [range].
double snapTemperature(
  double celsius,
  TemperatureRange range, {
  double step = temperatureStep,
}) => _tenths((celsius / step).round() * step).clamp(range.min, range.max);

/// [value] plus [delta], to one decimal, kept inside [lo]..[hi].
double stepTemperature(double value, double delta, double lo, double hi) =>
    _tenths(value + delta).clamp(lo, hi);

double _fraction(double celsius, TemperatureRange range) =>
    range.max <= range.min
    ? 0
    : ((celsius - range.min) / (range.max - range.min)).clamp(0, 1).toDouble();

/// The screen angle of [celsius] on the 270° arc of [range].
double dialAngle(double celsius, TemperatureRange range) =>
    _start + _sweep * _fraction(celsius, range);

/// The snapped temperature at screen [angle] (radians, clockwise from the
/// right); the gap at the bottom goes to the nearer end.
double dialTemperature(double angle, TemperatureRange range) {
  if (range.max <= range.min) return range.min;
  final along = (angle - _start) % _tau;
  final fraction = along <= _sweep
      ? along / _sweep
      : (along - _sweep < (_tau - _sweep) / 2 ? 1.0 : 0.0);
  return snapTemperature(
    range.min + fraction * (range.max - range.min),
    range,
    step: dialSnapStep,
  );
}

/// A circular target picker. It only reports the chosen value; sending is the
/// caller's business.
class TemperatureDial extends StatelessWidget {
  const TemperatureDial({
    super.key,
    required this.target,
    required this.range,
    required this.current,
    required this.enabled,
    required this.onChanged,
  });

  final double? target;
  final TemperatureRange range;
  final double? current;
  final bool enabled;
  final ValueChanged<double> onChanged;

  bool get _active => enabled && target != null;

  void _report(Offset local, Size size) {
    final d = local - size.center(Offset.zero);
    if (d.distance < size.shortestSide * 0.2) return;
    onChanged(dialTemperature(math.atan2(d.dy, d.dx), range));
  }

  void _nudge(double delta) =>
      onChanged(snapTemperature(target! + delta, range));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = target;
    final label = t == null
        ? 'no target set'
        : 'Target ${formatTemperature(t)}';
    return Semantics(
      slider: _active,
      enabled: _active,
      readOnly: !_active,
      label: _active ? null : label,
      value: _active ? label : null,
      increasedValue: _active
          ? 'Target ${formatTemperature(snapTemperature(t! + temperatureStep, range))}'
          : null,
      decreasedValue: _active
          ? 'Target ${formatTemperature(snapTemperature(t! - temperatureStep, range))}'
          : null,
      onIncrease: _active ? () => _nudge(temperatureStep) : null,
      onDecrease: _active ? () => _nudge(-temperatureStep) : null,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            final size = Size.square(box.biggest.shortestSide);
            return SizedBox.fromSize(
              size: size,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapDown: _active
                    ? (d) => _report(d.localPosition, size)
                    : null,
                onPanUpdate: _active
                    ? (d) => _report(d.localPosition, size)
                    : null,
                child: CustomPaint(
                  painter: _DialPainter(
                    scheme: theme.colorScheme,
                    range: range,
                    target: t,
                    current: current,
                    active: _active,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          label,
                          style: theme.textTheme.displaySmall,
                          textAlign: TextAlign.center,
                        ),
                        Text(
                          'Current ${formatTemperature(current)}',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.scheme,
    required this.range,
    required this.target,
    required this.current,
    required this.active,
  });

  final ColorScheme scheme;
  final TemperatureRange range;
  final double? target;
  final double? current;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 14.0;
    final radius = size.shortestSide / 2 - stroke;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: radius);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..color = scheme.outlineVariant;
    canvas.drawArc(rect, _start, _sweep, false, track);

    final t = target;
    if (t != null) {
      final color = active
          ? scheme.primary
          : scheme.onSurface.withValues(alpha: 0.38);
      final angle = dialAngle(t, range);
      canvas.drawArc(rect, _start, angle - _start, false, track..color = color);
      final handle = center + Offset.fromDirection(angle, radius);
      canvas.drawCircle(handle, stroke * 0.9, Paint()..color = color);
      canvas.drawCircle(handle, stroke * 0.45, Paint()..color = scheme.surface);
    }

    final c = current;
    if (c != null && c >= range.min && c <= range.max) {
      final a = dialAngle(c, range);
      canvas.drawLine(
        center + Offset.fromDirection(a, radius - stroke * 1.2),
        center + Offset.fromDirection(a, radius - stroke * 2.2),
        Paint()
          ..color = scheme.onSurface
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.scheme != scheme ||
      old.range != range ||
      old.target != target ||
      old.current != current ||
      old.active != active;
}
