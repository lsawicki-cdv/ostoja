import 'action_kind.dart';
import 'channel_function.dart';
import 'channel_state.dart';
import 'location.dart';
import 'state_kind.dart';

class GroupMember {
  const GroupMember({
    required this.channelId,
    required this.online,
    required this.state,
  });

  final int channelId;
  final bool online;
  final ChannelState state;
}

/// Counts over a group's members. [word] names what [active] counts; it is
/// null for a kind with no such value.
class GroupSummary {
  const GroupSummary({
    required this.total,
    required this.offline,
    required this.known,
    required this.active,
    this.word,
  });

  final int total;
  final int offline;
  final int known;
  final int active;
  final String? word;
}

class ChannelGroup {
  const ChannelGroup({
    required this.id,
    required this.caption,
    required this.location,
    required this.function,
    required this.actions,
    required this.members,
    this.userIconId,
    this.altIcon = 0,
  });

  final int id;
  final String caption;
  final Location location;
  final ChannelFunction function;
  final int? userIconId;
  final int altIcon;
  final Set<ActionKind> actions;
  final List<GroupMember> members;

  /// Whether a card draws a one-tap control for [kind].
  bool offers(ActionKind kind) =>
      switch (kind) {
        ActionKind.shutPartially ||
        ActionKind.setLight ||
        ActionKind.setTemperature ||
        ActionKind.setTemperatures ||
        ActionKind.switchToProgram ||
        ActionKind.switchToManual => false,
        _ => true,
      } &&
      function.supports(kind) &&
      actions.contains(kind);

  /// A valve group cannot open while an online member is flooded or closed by
  /// hand, or does not report it.
  bool get canOpen =>
      function != ChannelFunction.valve ||
      members.every((m) {
        final s = m.state;
        return !m.online || (s is ValveState && s.canOpen);
      });

  GroupSummary get summary {
    final online = members.where((m) => m.online);
    final values = online.map(_active).whereType<bool>();
    return GroupSummary(
      total: members.length,
      offline: members.length - online.length,
      known: values.length,
      active: values.where((v) => v).length,
      word: switch (function.kind) {
        StateKind.switchKind || StateKind.light => 'on',
        StateKind.shutter || StateKind.valve || StateKind.binary => 'closed',
        _ => null,
      },
    );
  }

  bool? _active(GroupMember m) => switch (m.state) {
    SwitchState(:final on) => on,
    LightState(:final on) => on,
    ShutterState(:final shutPercent) =>
      shutPercent == null ? null : shutPercent >= 98,
    ValveState(:final closed) => closed,
    BinaryState(:final hi) => hi,
    _ => null,
  };
}
