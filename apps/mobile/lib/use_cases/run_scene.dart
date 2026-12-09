import '../domain/entities/scene.dart';
import '../domain/errors/errors.dart';
import '../domain/repositories/scene_repository.dart';

class RunScene {
  const RunScene(this._scenes);

  final SceneRepository _scenes;

  /// Refuses a scene that cannot run, before any request.
  Future<void> call(Scene scene) async {
    if (!scene.canRun) {
      throw const ActionRejected('The scene cannot run now');
    }
    await _scenes.execute(scene.id);
  }
}
