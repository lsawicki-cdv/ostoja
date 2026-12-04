import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../../domain/entities/weekly_schedule.dart';
import '../channel_texts.dart';
import '../ui/theme.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _minRowHeight = 4.0;
const _minRunHeight = 16.0;
const _labelWidth = 40.0;
const _headerHeight = 24.0;

/// The week as seven columns of 96 quarters, Monday first. A tap or a one
/// finger drag calls [onPaint] with the quarters (0..671) it passed over; two
/// fingers scroll when the grid is taller than the space it has. Each day
/// column is one semantics node whose "Set hours" action calls [onSetHours]
/// with the day (0 is Monday).
class ScheduleGrid extends StatefulWidget {
  const ScheduleGrid({
    super.key,
    required this.quarters,
    required this.programs,
    required this.onPaint,
    required this.onSetHours,
  });

  final List<int> quarters;
  final Map<int, Program> programs;
  final ValueChanged<List<int>> onPaint;
  final ValueChanged<int> onSetHours;

  @override
  State<ScheduleGrid> createState() => _ScheduleGridState();
}

class _ScheduleGridState extends State<ScheduleGrid> {
  final _scroll = ScrollController();
  final _pointers = <int>{};
  Offset? _last;
  // A single touch paints on its first move or when it lifts, so a second
  // finger arriving first scrolls without painting.
  bool _tap = false;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _down(PointerDownEvent e) {
    _pointers.add(e.pointer);
    if (_pointers.length == 1) {
      _last = e.localPosition;
      _tap = true;
    } else {
      _last = null;
      _tap = false;
    }
  }

  void _move(PointerMoveEvent e, Size size) {
    if (_pointers.length >= 2) {
      if (_scroll.hasClients) {
        final p = _scroll.position;
        p.jumpTo(
          (p.pixels - e.delta.dy / _pointers.length).clamp(
            p.minScrollExtent,
            p.maxScrollExtent,
          ),
        );
      }
      return;
    }
    final from = _last;
    if (from != null) _paint(from, e.localPosition, size);
    _tap = false;
    _last = e.localPosition;
  }

  void _up(PointerUpEvent e, Size size) {
    final from = _last;
    if (_tap && from != null && _pointers.length == 1) {
      _paint(from, from, size);
    }
    _cancel(e);
  }

  void _cancel(PointerEvent e) {
    _pointers.remove(e.pointer);
    _last = null;
    _tap = false;
  }

  /// Paints every cell on the straight line from [from] to [to].
  void _paint(Offset from, Offset to, Size size) {
    final cellW = size.width / 7;
    final cellH = size.height / 96;
    final steps = math.max(
      1,
      ((to - from).distance / math.min(cellW, cellH)).ceil() * 2,
    );
    final hit = <int>{};
    for (var i = 0; i <= steps; i++) {
      final p = Offset.lerp(from, to, i / steps)!;
      if (p.dx < 0 || p.dy < 0 || p.dx >= size.width || p.dy >= size.height) {
        continue;
      }
      hit.add((p.dx ~/ cellW) * 96 + p.dy ~/ cellH);
    }
    if (hit.isNotEmpty) widget.onPaint(hit.toList());
  }

  String _ranges(int day) {
    final schedule = WeeklySchedule(
      quarters: widget.quarters,
      programs: widget.programs,
    );
    return [
      for (final r in schedule.day(day + 1)) scheduleRangeText(r, schedule),
    ].join('; ');
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return LayoutBuilder(
      builder: (context, box) {
        final available = box.maxHeight - _headerHeight;
        final rowHeight = math.max(_minRowHeight, available / 96);
        final height = rowHeight * 96;
        final cellsWidth = box.maxWidth - _labelWidth;
        final size = Size(cellsWidth, height);
        final body = SizedBox(
          height: height,
          child: Row(
            children: [
              SizedBox(
                width: _labelWidth,
                child: Stack(
                  children: [
                    for (var h = 0; h < 24; h += 3)
                      Positioned(
                        top: h * 4 * rowHeight,
                        right: 4,
                        child: Text(
                          '${h.toString().padLeft(2, '0')}:00',
                          style: text.labelSmall,
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Listener(
                  key: const Key('schedule-grid-cells'),
                  onPointerDown: _down,
                  onPointerMove: (e) => _move(e, size),
                  onPointerUp: (e) => _up(e, size),
                  onPointerCancel: _cancel,
                  child: Row(
                    children: [
                      for (var d = 0; d < 7; d++)
                        Expanded(
                          child: Semantics(
                            container: true,
                            label: '${_days[d]} schedule',
                            value: _ranges(d),
                            customSemanticsActions: {
                              const CustomSemanticsAction(
                                label: 'Set hours',
                              ): () =>
                                  widget.onSetHours(d),
                            },
                            child: ExcludeSemantics(
                              child: _Day(d, widget.quarters, rowHeight),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
        return Column(
          children: [
            SizedBox(
              height: _headerHeight,
              child: Row(
                children: [
                  const SizedBox(width: _labelWidth),
                  for (final d in _days)
                    Expanded(
                      child: Center(child: Text(d, style: text.labelSmall)),
                    ),
                ],
              ),
            ),
            Expanded(
              child: available / 96 < _minRowHeight
                  ? SingleChildScrollView(
                      controller: _scroll,
                      physics: const NeverScrollableScrollPhysics(),
                      child: body,
                    )
                  : DecoratedBox(
                      decoration: BoxDecoration(color: scheme.surface),
                      child: body,
                    ),
            ),
          ],
        );
      },
    );
  }
}

/// One day: its runs of equal quarters, each filled in its program's colour.
class _Day extends StatelessWidget {
  const _Day(this.day, this.quarters, this.rowHeight);

  final int day;
  final List<int> quarters;
  final double rowHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.labelSmall;
    final runs = <Widget>[];
    var start = 0;
    for (var i = 1; i <= 96; i++) {
      final first = day * 96 + start;
      if (i == 96 || quarters[day * 96 + i] != quarters[first]) {
        final program = quarters[first];
        final colour = programColour(scheme, program);
        final height = (i - start) * rowHeight;
        runs.add(
          Container(
            height: height,
            decoration: BoxDecoration(
              color: colour.fill,
              border: Border(
                left: BorderSide(color: scheme.surface, width: 0.5),
                right: BorderSide(color: scheme.surface, width: 0.5),
              ),
            ),
            alignment: Alignment.center,
            child: program != 0 && height >= _minRunHeight
                ? Text(
                    '$program',
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: style?.copyWith(color: colour.text),
                  )
                : null,
          ),
        );
        start = i;
      }
    }
    return Column(children: runs);
  }
}
