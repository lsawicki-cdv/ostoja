import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/repositories/scene_repository.dart';

class FakeSceneRepository implements SceneRepository {
  List<Scene> scenes = [];
  Object? error;
  final executed = <int>[];
  final interrupted = <int>[];

  @override
  Future<List<Scene>> listScenes() async {
    if (error != null) throw error!;
    return scenes;
  }

  @override
  Future<void> execute(int sceneId) async {
    if (error != null) throw error!;
    executed.add(sceneId);
  }

  @override
  Future<void> interrupt(int sceneId) async {
    if (error != null) throw error!;
    interrupted.add(sceneId);
  }
}
