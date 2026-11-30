import 'package:flutter/material.dart';

import '../../../domain/entities/action_kind.dart';
import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/channel_state.dart';
import '../channel_texts.dart';
import '../channels/channel_list_controller.dart';
import '../error_banner.dart';
import '../ui/channel_screen.dart';
import '../ui/hue_track.dart';

/// Switch and the sliders of a light's parts (brightness, white temperature,
/// colour). It shares the list's [controller] (poll, pending tracker, action
/// handling), which the caller owns.
class LightScreen extends StatefulWidget {
  const LightScreen({
    super.key,
    required this.controller,
    required this.channelId,
  });

  final ChannelListController controller;
  final int channelId;

  @override
  State<LightScreen> createState() => _LightScreenState();
}

class _LightScreenState extends State<LightScreen>
    with ChannelScreenState<LightScreen> {
  @override
  ChannelListController get list => widget.controller;

  @override
  int get channelId => widget.channelId;

  int? _chosenBrightness;
  int? _seenBrightness;
  int? _chosenWhite;
  int? _seenWhite;
  int? _chosenHue;
  int? _seenHue;
  int? _chosenColour;
  int? _seenColour;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([list, list.tracker]),
      builder: (context, _) {
        final channel = this.channel;
        final banner = list.banner;
        return Scaffold(
          appBar: AppBar(title: Text(channel?.caption ?? 'Light')),
          body: Column(
            children: [
              if (banner != null) ErrorBanner(message: banner),
              Expanded(
                child: channel == null
                    ? LoadingUnlessBanner(hasBanner: banner != null)
                    : _content(channel),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _content(Channel channel) {
    final state = channel.state;
    final light = state is LightState ? state : null;
    // A new reported value replaces the user's unsent choice for that slider.
    if (light?.brightness != _seenBrightness) {
      _seenBrightness = light?.brightness;
      _chosenBrightness = null;
    }
    if (light?.whiteTemperature != _seenWhite) {
      _seenWhite = light?.whiteTemperature;
      _chosenWhite = null;
    }
    if (light?.hue != _seenHue) {
      _seenHue = light?.hue;
      _chosenHue = null;
    }
    if (light?.colorBrightness != _seenColour) {
      _seenColour = light?.colorBrightness;
      _chosenColour = null;
    }
    final brightness = _chosenBrightness ?? _seenBrightness;
    final white = _chosenWhite ?? _seenWhite;
    final hue = _chosenHue ?? _seenHue;
    final colour = _chosenColour ?? _seenColour;
    final online = channel.online;
    final canSet = online && channel.offers(ActionKind.setLight);
    final colourKnown = _seenHue != null && _seenColour != null;
    final function = channel.function;
    final pendingLabel = pendingText(list.tracker.statusOf(channel.id));
    final error = list.actionError(channel.id);
    final theme = Theme.of(context);

    void send(ChannelAction action) => list.act(channel, action);

    void release(int value, int? reported, ChannelAction Function() action) {
      if (value != reported) send(action());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!online) const Text('offline'),
          if (channel.offers(ActionKind.turnOn) &&
              channel.offers(ActionKind.turnOff))
            Align(
              alignment: Alignment.centerRight,
              child: Semantics(
                label: channel.caption,
                child: Switch(
                  key: const Key('light-switch'),
                  value: light?.on ?? false,
                  onChanged: online
                      ? (v) => send(v ? const TurnOn() : const TurnOff())
                      : null,
                ),
              ),
            ),
          if (function.hasDimmer)
            _slider(
              key: const Key('brightness-slider'),
              label: 'Brightness',
              value: brightness,
              max: 100,
              enabled: canSet && _seenBrightness != null,
              onChanged: (v) => setState(() => _chosenBrightness = v),
              onEnd: (v) =>
                  release(v, _seenBrightness, () => SetLight(brightness: v)),
            ),
          if (function.hasCct)
            _slider(
              key: const Key('white-temperature-slider'),
              label: 'White temperature',
              value: white,
              max: 100,
              ends: ('warm', 'cold'),
              enabled: canSet && _seenWhite != null,
              onChanged: (v) => setState(() => _chosenWhite = v),
              onEnd: (v) =>
                  release(v, _seenWhite, () => SetLight(whiteTemperature: v)),
            ),
          if (function.hasRgb) ...[
            _slider(
              key: const Key('hue-slider'),
              label: 'Colour',
              value: hue,
              max: 359,
              unit: '°',
              track: hueTrack(),
              enabled: canSet && colourKnown,
              onChanged: (v) => setState(() => _chosenHue = v),
              onEnd: (v) => release(
                v,
                _seenHue,
                () => SetLight(hue: v, colorBrightness: colour),
              ),
            ),
            _slider(
              key: const Key('colour-brightness-slider'),
              label: 'Colour brightness',
              value: colour,
              max: 100,
              enabled: canSet && colourKnown,
              onChanged: (v) => setState(() => _chosenColour = v),
              onEnd: (v) => release(
                v,
                _seenColour,
                () => SetLight(hue: hue, colorBrightness: v),
              ),
            ),
          ],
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
    required int max,
    required bool enabled,
    required ValueChanged<int> onChanged,
    required ValueChanged<int> onEnd,
    String unit = ' %',
    (String, String)? ends,
    Gradient? track,
  }) {
    final text = value == null ? 'unknown' : '$value$unit';
    final theme = Theme.of(context);
    Widget slider = Slider(
      key: key,
      value: (value ?? 0).toDouble(),
      min: 0,
      max: max.toDouble(),
      divisions: max,
      semanticFormatterCallback: (_) => text,
      onChanged: enabled ? (v) => onChanged(v.round()) : null,
      onChangeEnd: enabled ? (v) => onEnd(v.round()) : null,
    );
    if (track != null) {
      // The gradient shows through the slider's transparent track.
      slider = Stack(
        alignment: Alignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: track,
                borderRadius: BorderRadius.circular(2),
              ),
              child: const SizedBox(height: 4, width: double.infinity),
            ),
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: Colors.transparent,
              inactiveTrackColor: Colors.transparent,
              disabledActiveTrackColor: Colors.transparent,
              disabledInactiveTrackColor: Colors.transparent,
              activeTickMarkColor: Colors.transparent,
              inactiveTickMarkColor: Colors.transparent,
              disabledActiveTickMarkColor: Colors.transparent,
              disabledInactiveTickMarkColor: Colors.transparent,
            ),
            child: slider,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // The slider's own node carries the label and value for screen readers.
        ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: theme.textTheme.titleMedium),
              Text(text, style: theme.textTheme.titleMedium),
            ],
          ),
        ),
        MergeSemantics(
          child: Semantics(label: label, child: slider),
        ),
        if (ends != null)
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(ends.$1, style: theme.textTheme.bodySmall),
                  Text(ends.$2, style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
