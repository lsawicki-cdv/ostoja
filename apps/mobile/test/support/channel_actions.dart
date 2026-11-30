import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';

/// The actions a cloud would list for a channel of [function]: all it supports.
Set<ActionKind> actionsFor(ChannelFunction function) => {
  for (final k in ActionKind.values)
    if (function.supports(k)) k,
};
