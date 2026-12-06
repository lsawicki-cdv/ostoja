import 'package:flutter/material.dart';

import '../../../domain/entities/action_kind.dart';
import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/channel_group.dart';
import '../../../domain/entities/user_icon.dart';
import '../channel_texts.dart';
import '../icons/channel_icon.dart';
import '../pending_tracker.dart';
import 'channel_card.dart';

/// A channel group: icon, caption, summary line, and one button per action.
class GroupCard extends StatelessWidget {
  const GroupCard({
    super.key,
    required this.group,
    required this.onAction,
    this.userIcon,
    this.pending,
    this.actionError,
  });

  final ChannelGroup group;
  final UserIcon? userIcon;
  final PendingStatus? pending;
  final String? actionError;
  final void Function(ChannelAction action) onAction;

  static const _kinds = <(ActionKind, ChannelAction)>[
    (ActionKind.turnOn, TurnOn()),
    (ActionKind.turnOff, TurnOff()),
    (ActionKind.reveal, Reveal()),
    (ActionKind.shut, Shut()),
    (ActionKind.open, Open()),
    (ActionKind.close, Close()),
    (ActionKind.openClose, OpenClose()),
    (ActionKind.stop, Stop()),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final g = group;
    final anyOnline = g.members.any((m) => m.online);
    final offered = [
      for (final (kind, action) in _kinds)
        if (g.offers(kind)) (kind, action),
    ];
    return Card(
      key: Key('group-card-${g.id}'),
      color: anyOnline
          ? scheme.surfaceContainer
          : scheme.surfaceContainerLowest,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: anyOnline ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              UserIconImage(
                icon: userIcon,
                index: 0,
                fallback: Icon(
                  builtInIcon(g.function),
                  size: ChannelIcon.size,
                ),
              ),
              const SizedBox(height: 8),
              Text(g.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
              Text(groupSummaryText(g.summary)),
              if (pending != null) PendingLine(pending),
              if (actionError != null) ActionErrorLine(actionError!),
              if (offered.isNotEmpty)
                Wrap(
                  children: [
                    for (final (kind, action) in offered)
                      TextButton(
                        onPressed:
                            anyOnline && (kind != ActionKind.open || g.canOpen)
                            ? () => onAction(action)
                            : null,
                        child: Text(actionLabel(g.function, kind)),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
