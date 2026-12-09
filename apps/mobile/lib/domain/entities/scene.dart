import 'location.dart';

/// What a scene can be asked to do.
enum SceneActionKind { execute, interrupt }

sealed class SceneState {
  const SceneState();
}

final class SceneIdle extends SceneState {
  const SceneIdle();
}

/// [left] is null when the cloud reports nothing left while the scene runs.
final class SceneRunning extends SceneState {
  const SceneRunning({this.left});

  final Duration? left;
}

class Scene {
  const Scene({
    required this.id,
    required this.caption,
    required this.location,
    required this.enabled,
    required this.actions,
    required this.state,
    this.userIconId,
    this.altIcon = 0,
  });

  final int id;
  final String caption;
  final Location location;
  final bool enabled;
  final int? userIconId;
  final int altIcon;
  final Set<SceneActionKind> actions;
  final SceneState state;

  bool get canRun =>
      enabled &&
      state is SceneIdle &&
      actions.contains(SceneActionKind.execute);

  bool get canStop =>
      state is SceneRunning && actions.contains(SceneActionKind.interrupt);
}
