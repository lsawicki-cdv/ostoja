import '../entities/scene.dart';

abstract interface class SceneRepository {
  Future<List<Scene>> listScenes();
  Future<void> execute(int sceneId);
  Future<void> interrupt(int sceneId);
}
