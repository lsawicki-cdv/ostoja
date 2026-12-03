import 'package:flutter/material.dart';

import '../channel_texts.dart';
import '../ui/theme.dart';

const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// What Apply returns: [days] (0 is Monday), the quarters [from] to [to]
/// (0..96, [to] exclusive) and the [program] to paint them with.
typedef SetHoursChoice = ({Set<int> days, int from, int to, int program});

/// Paints a time span on chosen days with 48 dp controls only: the accessible
/// path to every edit the grid allows.
class SetHoursDialog extends StatefulWidget {
  const SetHoursDialog({
    super.key,
    required this.days,
    required this.programs,
    required this.program,
  });

  /// Days selected at first.
  final Set<int> days;

  /// The loaded program keys; Off (0) is always offered.
  final List<int> programs;

  /// The program selected at first.
  final int program;

  @override
  State<SetHoursDialog> createState() => _SetHoursDialogState();
}

class _SetHoursDialogState extends State<SetHoursDialog> {
  late final Set<int> _selected = {...widget.days};
  late int _program = widget.program;
  int _from = 0;
  int _to = 4;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final valid = _selected.isNotEmpty && _to > _from;
    return AlertDialog(
      title: const Text('Set hours'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      contentPadding: const EdgeInsets.symmetric(horizontal: 16),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 4,
              children: [
                for (var d = 0; d < 7; d++)
                  FilterChip(
                    key: Key('hours-day-$d'),
                    label: Text(_days[d]),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                    selected: _selected.contains(d),
                    onSelected: (on) => setState(
                      () => on ? _selected.add(d) : _selected.remove(d),
                    ),
                  ),
              ],
            ),
            _TimeRow(
              label: 'From',
              keyPrefix: 'hours-from',
              value: _from,
              onChanged: (v) => setState(() => _from = v),
            ),
            _TimeRow(
              label: 'To',
              keyPrefix: 'hours-to',
              value: _to,
              onChanged: (v) => setState(() => _to = v),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final p in [0, ...widget.programs])
                  ChoiceChip(
                    key: Key('hours-program-$p'),
                    label: Text(p == 0 ? 'Off' : '$p'),
                    selected: p == _program,
                    showCheckmark: false,
                    backgroundColor: programColour(scheme, p).fill,
                    selectedColor: programColour(scheme, p).fill,
                    labelStyle: TextStyle(color: programColour(scheme, p).text),
                    side: p == _program
                        ? BorderSide(color: scheme.onSurface, width: 2)
                        : BorderSide.none,
                    onSelected: (_) => setState(() => _program = p),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('hours-apply'),
          onPressed: valid
              ? () => Navigator.of(context).pop((
                  days: {..._selected},
                  from: _from,
                  to: _to,
                  program: _program,
                ))
              : null,
          child: const Text('Apply'),
        ),
      ],
    );
  }
}

/// A time of day in quarters (0..96) with `−`, a dropdown and `+`.
class _TimeRow extends StatelessWidget {
  const _TimeRow({
    required this.label,
    required this.keyPrefix,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final String keyPrefix;
  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 48, child: Text(label)),
        IconButton(
          key: Key('$keyPrefix-down'),
          icon: const Icon(Icons.remove),
          tooltip: 'Earlier $label time',
          onPressed: value > 0 ? () => onChanged(value - 1) : null,
        ),
        DropdownButton<int>(
          key: Key(keyPrefix),
          value: value,
          items: [
            for (var q = 0; q <= 96; q++)
              DropdownMenuItem(value: q, child: Text(clockText(q * 15))),
          ],
          onChanged: (v) => onChanged(v!),
        ),
        IconButton(
          key: Key('$keyPrefix-up'),
          icon: const Icon(Icons.add),
          tooltip: 'Later $label time',
          onPressed: value < 96 ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}
