import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/weekly_schedule.dart';
import '../../../domain/errors/errors.dart';
import '../../../use_cases/save_schedule.dart';
import '../channel_texts.dart';
import '../channels/channel_list_controller.dart';
import '../error_banner.dart';
import '../ui/theme.dart';
import 'schedule_grid.dart';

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

  void _paint(List<int> indices) {
    setState(() {
      for (final i in indices) {
        _quarters[i] = _brush;
      }
    });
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
      navigator.pop();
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
        navigator.pop();
        messenger.showSnackBar(const SnackBar(content: Text(_openAgain)));
      }
    } on Unauthorized {
      // The controller has signed out.
      if (mounted) setState(() => _saving = false);
    } on Object catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = switch (e) {
          ActionRejected(:final message) => message,
          NotReachable() => cannotReachBanner,
          ServerError() => serverErrorBanner,
          InvalidSchedule() => 'This schedule cannot be saved.',
          _ => throw e,
        };
      });
    }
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
              onPressed: _dirty && !_saving ? _save : null,
              child: const Text('Save'),
            ),
          ],
        ),
        body: Column(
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
                  child: ScheduleGrid(quarters: _quarters, onPaint: _paint),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
              side: BorderSide(
                color: p == selected ? scheme.onSurface : Colors.transparent,
                width: p == selected ? 2 : 0,
              ),
              onSelected: enabled ? (_) => onSelected(p) : null,
            ),
        ],
      ),
    );
  }
}
