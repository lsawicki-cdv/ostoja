import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/weekly_schedule.dart';
import '../../../domain/errors/errors.dart';
import '../../../use_cases/save_schedule.dart';
import '../channel_texts.dart';
import '../channels/channel_list_controller.dart';
import '../error_banner.dart';
import '../ui/layout.dart';
import '../ui/theme.dart';
import '../ui/temperature_dial.dart';
import 'schedule_grid.dart';
import 'set_hours_dialog.dart';

/// Edits a thermostat's weekly schedule and saves it through [controller].
/// The channel as loaded when the screen opened is what edits start from and
/// what Save compares against.
class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({
    super.key,
    required this.controller,
    required this.channelId,
  });

  final ChannelListController controller;
  final int channelId;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late Channel _loaded;
  late List<int> _quarters;
  late Map<int, Program> _programs;
  int _brush = 0;
  bool _saving = false;
  String? _error;

  ChannelListController get _list => widget.controller;

  Channel? _current() {
    for (final c in _list.channels ?? const <Channel>[]) {
      if (c.id == widget.channelId) return c;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _reset(_current()!);
  }

  void _reset(Channel channel) {
    _loaded = channel;
    _quarters = List.of(channel.schedule!.quarters);
    _programs = Map.of(channel.schedule!.programs);
    if (_brush != 0 && !_programs.containsKey(_brush)) _brush = 0;
  }

  bool get _dirty =>
      !listEquals(_quarters, _loaded.schedule!.quarters) ||
      !mapEquals(_programs, _loaded.schedule!.programs);

  void _paint(List<int> indices, [int? program]) {
    setState(() {
      for (final i in indices) {
        _quarters[i] = program ?? _brush;
      }
    });
  }

  Future<void> _setHours(Set<int> days) async {
    final choice = await showDialog<SetHoursChoice>(
      context: context,
      builder: (_) => SetHoursDialog(
        days: days,
        programs: _programs.keys.toList()..sort(),
        program: _brush,
      ),
    );
    if (choice == null || !mounted) return;
    _paint([
      for (final d in choice.days)
        for (var q = choice.from; q < choice.to; q++) d * 96 + q,
    ], choice.program);
  }

  Future<void> _editProgram(int key) async {
    final edited = await showDialog<Program>(
      context: context,
      // The app has one Navigator; this keeps the dialog inside the screen's
      // own app, which the golden of it needs.
      useRootNavigator: false,
      builder: (_) => _SetpointDialog(
        program: _programs[key]!,
        range: _loaded.temperatureRange ?? (min: 5.0, max: 30.0),
        offset: _loaded.heatCoolOffset ?? 0,
      ),
    );
    if (edited == null || !mounted) return;
    setState(() => _programs[key] = edited);
  }

  Future<void> _save() async {
    if (_saving) return;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _saving = true;
      _error = null;
    });
    final edited = _loaded.schedule!.copyWith(
      quarters: List.of(_quarters),
      programs: Map.of(_programs),
    );
    try {
      await _list.saveSchedule(_loaded, edited);
      if (mounted) navigator.pop();
      messenger.showSnackBar(const SnackBar(content: Text('Schedule saved')));
    } on Conflict {
      final fresh = _current();
      final changed =
          fresh?.schedule != null &&
          !identical(fresh!.schedule!.source, _loaded.schedule!.source);
      if (changed && mounted) {
        setState(() {
          _reset(fresh);
          _saving = false;
        });
        messenger.showSnackBar(const SnackBar(content: Text(_reloaded)));
      } else {
        if (mounted) navigator.pop();
        messenger.showSnackBar(const SnackBar(content: Text(_openAgain)));
      }
    } on Unauthorized {
      // The controller has signed out.
      if (mounted) setState(() => _saving = false);
    } on ActionRejected catch (e) {
      _fail(e.message);
    } on NotReachable {
      _fail(cannotReachBanner);
    } on ServerError {
      _fail(serverErrorBanner);
    } on InvalidSchedule {
      _fail('This schedule cannot be saved.');
    }
  }

  void _fail(String message) {
    if (!mounted) return;
    setState(() {
      _saving = false;
      _error = message;
    });
  }

  Future<void> _confirmDiscard() async {
    if (_saving) return;
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Discard changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    // A text button's own colours would be green, or dark grey, on the bar.
    final onBar = Theme.of(context).appBarTheme.foregroundColor;
    return PopScope(
      canPop: !_dirty && !_saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmDiscard();
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Schedule'),
          actions: [
            TextButton(
              key: const Key('schedule-save'),
              style: TextButton.styleFrom(
                foregroundColor: onBar,
                disabledForegroundColor: onBar?.withValues(alpha: 0.6),
              ),
              onPressed: _dirty && !_saving ? _save : null,
              child: const Text('Save'),
            ),
          ],
        ),
        body: WideCap(
          child: Column(
            children: [
              if (error != null) ErrorBanner(message: error),
              _Palette(
                programs: _programs.keys.toList()..sort(),
                selected: _brush,
                enabled: !_saving,
                onSelected: (p) => setState(() => _brush = p),
              ),
              Expanded(
                child: IgnorePointer(
                  ignoring: _saving,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: ScheduleGrid(
                      quarters: _quarters,
                      programs: _programs,
                      onPaint: _paint,
                      onSetHours: (d) => _setHours({d}),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton(
                    key: const Key('schedule-set-hours'),
                    onPressed: _saving ? null : () => _setHours({}),
                    child: const Text('Set hours…'),
                  ),
                ),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 168),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final p in _programs.keys.toList()..sort())
                        ListTile(
                          key: Key('program-$p'),
                          title: Text(programText(p, _programs[p])),
                          onTap: _editable(_programs[p]!) && !_saving
                              ? () => _editProgram(p)
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool _editable(Program p) =>
    p.mode == ThermostatMode.heat ||
    p.mode == ThermostatMode.cool ||
    p.mode == ThermostatMode.heatCool;

const _reloaded =
    'The schedule was changed elsewhere. It has been reloaded; make your '
    'changes again.';
const _openAgain =
    'The schedule was changed elsewhere. Open it again to see the current '
    'one.';

/// One chip per program plus Off, in the program's colour; the selected one
/// is the brush.
class _Palette extends StatelessWidget {
  const _Palette({
    required this.programs,
    required this.selected,
    required this.enabled,
    required this.onSelected,
  });

  final List<int> programs;
  final int selected;
  final bool enabled;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Wrap(
        spacing: 8,
        children: [
          for (final p in [0, ...programs])
            ChoiceChip(
              key: Key('palette-$p'),
              label: Text(p == 0 ? 'Off' : '$p'),
              selected: p == selected,
              showCheckmark: false,
              backgroundColor: programColour(scheme, p).fill,
              selectedColor: programColour(scheme, p).fill,
              labelStyle: TextStyle(color: programColour(scheme, p).text),
              side: p == selected
                  ? BorderSide(color: scheme.onSurface, width: 2)
                  : BorderSide.none,
              onSelected: enabled ? (_) => onSelected(p) : null,
            ),
        ],
      ),
    );
  }
}

/// A stepper per setpoint the program's mode uses, in [temperatureStep]
/// inside [range]; for heat and cool, heat stays at most cool minus [offset].
/// A setpoint loaded outside the range is shown as loaded and moves inside on
/// its first step.
class _SetpointDialog extends StatefulWidget {
  const _SetpointDialog({
    required this.program,
    required this.range,
    required this.offset,
  });

  final Program program;
  final TemperatureRange range;
  final double offset;

  @override
  State<_SetpointDialog> createState() => _SetpointDialogState();
}

class _SetpointDialogState extends State<_SetpointDialog> {
  late double _heat = widget.program.heat ?? widget.range.min;
  late double _cool = widget.program.cool ?? widget.range.max;

  bool get _both => widget.program.mode == ThermostatMode.heatCool;

  Program get _result => Program(
    mode: widget.program.mode,
    heat: widget.program.mode == ThermostatMode.cool
        ? widget.program.heat
        : _heat,
    cool: widget.program.mode == ThermostatMode.heat
        ? widget.program.cool
        : _cool,
  );

  @override
  Widget build(BuildContext context) {
    final r = widget.range;
    final heatMax = _both ? math.min(r.max, _cool - widget.offset) : r.max;
    final coolMin = _both ? math.max(r.min, _heat + widget.offset) : r.min;
    final mode = widget.program.mode;
    return AlertDialog(
      title: const Text('Setpoints'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (mode != ThermostatMode.cool)
            _Stepper(
              label: 'Heat',
              keyPrefix: 'setpoint-heat',
              value: _heat,
              min: r.min,
              max: heatMax,
              onChanged: (v) => setState(() => _heat = v),
            ),
          if (mode != ThermostatMode.heat)
            _Stepper(
              label: 'Cool',
              keyPrefix: 'setpoint-cool',
              value: _cool,
              min: coolMin,
              max: r.max,
              onChanged: (v) => setState(() => _cool = v),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('setpoint-ok'),
          onPressed: () => Navigator.of(context).pop(_result),
          child: const Text('OK'),
        ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.keyPrefix,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final String keyPrefix;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;

  double _step(double delta) {
    final hi = math.max(min, max);
    return stepTemperature(value, delta, min, hi);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(width: 48, child: Text(label)),
        IconButton(
          key: Key('$keyPrefix-down'),
          icon: const Icon(Icons.remove),
          tooltip: 'Lower ${label.toLowerCase()} setpoint',
          onPressed: value > min
              ? () => onChanged(_step(-temperatureStep))
              : null,
        ),
        Expanded(
          child: Text(
            formatTemperature(value),
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          key: Key('$keyPrefix-up'),
          icon: const Icon(Icons.add),
          tooltip: 'Raise ${label.toLowerCase()} setpoint',
          onPressed: value < max
              ? () => onChanged(_step(temperatureStep))
              : null,
        ),
      ],
    );
  }
}
