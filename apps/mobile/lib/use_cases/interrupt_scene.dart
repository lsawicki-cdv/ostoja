import '../domain/entities/scene.dart';
import '../domain/errors/errors.dart';
import '../domain/repositories/scene_repository.dart';

class InterruptScene {
  const InterruptScene(this._scenes);

  final SceneRepository _scenes;

  /// Refuses a scene that cannot stop, before any request.
  Future<void> call(Scene scene) async {
    if (!scene.canStop) {
      throw const ActionRejected('The scene is not running');
    }
    await _scenes.interrupt(scene.id);
  }
}
