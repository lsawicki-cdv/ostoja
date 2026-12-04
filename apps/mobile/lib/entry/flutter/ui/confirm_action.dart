import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../channel_texts.dart';

/// Ids of the channels whose dialog is open.
final _open = <int>{};

/// Asks before [action] is sent when ADR-0013 says so; true to send it. A call
/// for a channel whose dialog is already open returns false.
Future<bool> confirmAction(
  BuildContext context,
  Channel channel,
  ChannelAction action,
) async {
  if (!channel.function.needsConfirmation(action.kind)) return true;
  if (!_open.add(channel.id)) return false;
  final verb = actionLabel(channel.function, action.kind);
  try {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => ConfirmActionDialog(verb: verb, caption: channel.caption),
    );
    return result ?? false;
  } finally {
    _open.remove(channel.id);
  }
}

/// The confirmation dialog: pops true for the verb button, false for Cancel.
class ConfirmActionDialog extends StatelessWidget {
  const ConfirmActionDialog({
    super.key,
    required this.verb,
    required this.caption,
  });

  final String verb;
  final String caption;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('$verb $caption?'),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(false),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(true),
        child: Text(verb),
      ),
    ],
  );
}
