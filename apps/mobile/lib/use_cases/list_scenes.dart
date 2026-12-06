import '../domain/entities/scene.dart';
import '../domain/repositories/scene_repository.dart';

class ListScenes {
  const ListScenes(this._scenes);

  final SceneRepository _scenes;

  Future<List<Scene>> call() => _scenes.listScenes();
}
