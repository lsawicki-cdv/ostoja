import 'action_kind.dart';
import 'channel_function.dart';
import 'channel_state.dart';
import 'location.dart';

class Channel {
  const Channel({
    required this.id,
    required this.caption,
    required this.location,
    required this.function,
    required this.state,
    required this.online,
    required this.actions,
    this.temperatureRange,
    this.userIconId,
  });

  final int id;
  final String caption;
  final Location location;
  final ChannelFunction function;
  final ChannelState state;
  final bool online;

  /// What the cloud lists in `possibleActions`, limited to the kinds we know.
  final Set<ActionKind> actions;
  final ({double min, double max})? temperatureRange;
  final int? userIconId;

  /// Whether the UI draws a control for [kind]: the function supports it and
  /// the cloud lists it for this channel.
  bool offers(ActionKind kind) =>
      function.supports(kind) && actions.contains(kind);
}
