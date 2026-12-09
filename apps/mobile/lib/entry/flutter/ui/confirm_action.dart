import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../channel_texts.dart';

/// Keys (kind, id) of the subjects whose dialog is open.
final _open = <(String, int)>{};

/// Asks "`verb` `caption`?" when [needed]; true to go on. A call for a [key]
/// whose dialog is already open returns false.
Future<bool> confirmSubject(
  BuildContext context, {
  required (String, int) key,
  required bool needed,
  required String verb,
  required String caption,
  String? message,
}) async {
  if (!needed) return true;
  if (!_open.add(key)) return false;
  try {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) =>
          ConfirmActionDialog(verb: verb, caption: caption, message: message),
    );
    return result ?? false;
  } finally {
    _open.remove(key);
  }
}

/// Asks before [action] is sent when ADR-0013 says so; true to send it.
Future<bool> confirmAction(
  BuildContext context,
  Channel channel,
  ChannelAction action,
) => confirmSubject(
  context,
  key: ('channel', channel.id),
  needed: channel.function.needsConfirmation(action.kind),
  verb: actionLabel(channel.function, action.kind),
  caption: channel.caption,
);

/// The confirmation dialog: pops true for the verb button, false for Cancel.
class ConfirmActionDialog extends StatelessWidget {
  const ConfirmActionDialog({
    super.key,
    required this.verb,
    required this.caption,
    this.message,
  });

  final String verb;
  final String caption;

  /// An optional line under the title.
  final String? message;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('$verb $caption?'),
    content: message == null ? null : Text(message!),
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
