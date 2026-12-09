import 'package:flutter/material.dart';

import '../../../domain/entities/scene.dart';
import '../../../domain/entities/user_icon.dart';
import '../icons/channel_icon.dart';
import 'channel_card.dart';
import 'scene_countdown.dart';

/// A scene: icon, caption, state line, and Run or Stop.
class SceneCard extends StatelessWidget {
  const SceneCard({
    super.key,
    required this.scene,
    required this.onRun,
    required this.onStop,
    this.userIcon,
    this.actionError,
  });

  final Scene scene;
  final UserIcon? userIcon;
  final String? actionError;
  final VoidCallback onRun;
  final VoidCallback onStop;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final s = scene;
    final state = s.state;
    return Card(
      key: Key('scene-card-${s.id}'),
      color: s.enabled
          ? scheme.surfaceContainer
          : scheme.surfaceContainerLowest,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: DefaultTextStyle.merge(
          style: TextStyle(
            color: s.enabled ? scheme.onSurface : scheme.onSurfaceVariant,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              UserIconImage(
                icon: userIcon,
                index: 0,
                fallback: const Icon(
                  Icons.play_circle_outline,
                  size: ChannelIcon.size,
                ),
              ),
              const SizedBox(height: 8),
              Text(s.caption, maxLines: 2, overflow: TextOverflow.ellipsis),
              if (!s.enabled) const Text('Disabled'),
              if (state is SceneRunning) SceneCountdown(left: state.left),
              if (actionError != null) ActionErrorLine(actionError!),
              if (s.canRun || s.canStop)
                Wrap(
                  children: [
                    if (s.canRun)
                      TextButton(onPressed: onRun, child: const Text('Run')),
                    if (s.canStop)
                      TextButton(onPressed: onStop, child: const Text('Stop')),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
