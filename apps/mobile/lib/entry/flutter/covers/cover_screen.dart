import 'package:flutter/material.dart';

import '../../../domain/entities/action_kind.dart';
import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/channel_state.dart';
import '../channel_texts.dart';
import '../channels/channel_list_controller.dart';
import '../error_banner.dart';
import '../ui/confirm_action.dart';
import '../ui/channel_screen.dart';
import '../ui/layout.dart';

/// Position and tilt sliders with Reveal, Shut, Stop and Set for one cover. It
/// shares the list's [controller] (poll, pending tracker, action handling),
/// which the caller owns.
class CoverScreen extends StatefulWidget {
  const CoverScreen({
    super.key,
    required this.controller,
    required this.channelId,
  });

  final ChannelListController controller;
  final int channelId;

  @override
  State<CoverScreen> createState() => _CoverScreenState();
}

class _CoverScreenState extends State<CoverScreen>
    with ChannelScreenState<CoverScreen> {
  @override
  ChannelListController get list => widget.controller;

  @override
  int get channelId => widget.channelId;

  int? _chosenPosition;
  int? _seenPosition;
  int? _chosenTilt;
  int? _seenTilt;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([list, list.tracker]),
      builder: (context, _) {
        final channel = this.channel;
        final banner = list.banner;
        return Scaffold(
          appBar: AppBar(title: Text(channel?.caption ?? 'Cover')),
          body: WideCap(
            child: Column(
              children: [
                if (banner != null) ErrorBanner(message: banner),
                Expanded(
                  child: channel == null
                      ? LoadingUnlessBanner(hasBanner: banner != null)
                      : _content(channel),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _content(Channel channel) {
    final state = channel.state;
    final reportedPosition = state is ShutterState ? state.shutPercent : null;
    final reportedTilt = state is ShutterState ? state.tiltPercent : null;
    final notCalibrated = state is ShutterState && state.notCalibrated;
    // A new reported value replaces the user's unsent choice for that slider.
    if (reportedPosition != _seenPosition) {
      _seenPosition = reportedPosition;
      _chosenPosition = null;
    }
    if (reportedTilt != _seenTilt) {
      _seenTilt = reportedTilt;
      _chosenTilt = null;
    }
    final position = _chosenPosition ?? reportedPosition;
    final tilt = _chosenTilt ?? reportedTilt;
    final movePosition =
        _chosenPosition != null && _chosenPosition != reportedPosition;
    final moveTilt = _chosenTilt != null && _chosenTilt != reportedTilt;
    final canMove =
        channel.online &&
        !notCalibrated &&
        channel.offers(ActionKind.shutPartially);
    final canSet = canMove && (movePosition || moveTilt);
    final pendingLabel = pendingText(list.tracker.statusOf(channel.id));
    final error = list.actionError(channel.id);
    final theme = Theme.of(context);

    Future<void> send(ChannelAction action) async {
      if (await confirmAction(context, channel, action) && mounted) {
        list.act(channel, action);
      }
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!channel.online) const Text('offline'),
          if (notCalibrated) const Text('Not calibrated'),
          _slider(
            key: const Key('position-slider'),
            label: 'Position',
            value: position,
            enabled: canMove && reportedPosition != null,
            onChanged: (v) => setState(() => _chosenPosition = v),
          ),
          if (channel.function.hasTilt)
            _slider(
              key: const Key('tilt-slider'),
              label: 'Tilt',
              value: tilt,
              enabled: canMove && reportedTilt != null,
              onChanged: (v) => setState(() => _chosenTilt = v),
            ),
          Wrap(
            children: [
              for (final (kind, action) in [
                (ActionKind.reveal, const Reveal()),
                (ActionKind.shut, const Shut()),
                (ActionKind.stop, const Stop()),
              ])
                if (channel.offers(kind))
                  TextButton(
                    onPressed: channel.online ? () => send(action) : null,
                    child: Text(actionLabel(channel.function, kind)),
                  ),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const Key('cover-set'),
            onPressed: canSet
                ? () => send(
                    ShutPartially(
                      percent: movePosition ? position : null,
                      tilt: moveTilt ? tilt : null,
                    ),
                  )
                : null,
            child: const Text('Set'),
          ),
          if (pendingLabel != null) Text(pendingLabel),
          if (error != null)
            Text(
              error,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
        ],
      ),
    );
  }

  Widget _slider({
    required Key key,
    required String label,
    required int? value,
    required bool enabled,
    required ValueChanged<int> onChanged,
  }) {
    final text = value == null ? 'unknown' : '$value %';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The slider's own node carries the label and value for screen readers.
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: Theme.of(context).textTheme.titleMedium),
              Text(text, style: Theme.of(context).textTheme.titleMedium),
            ],
          ),
        ),
        MergeSemantics(
          child: Semantics(
            label: label,
            child: Slider(
              key: key,
              value: (value ?? 0).toDouble(),
              min: 0,
              max: 100,
              divisions: 100,
              semanticFormatterCallback: (_) => text,
              onChanged: enabled ? (v) => onChanged(v.round()) : null,
            ),
          ),
        ),
      ],
    );
  }
}
