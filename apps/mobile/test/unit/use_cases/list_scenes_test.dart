import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/list_scenes.dart';

import 'fake_scene_repository.dart';

Scene scene({
  bool enabled = true,
  SceneState state = const SceneIdle(),
  Set<SceneActionKind> actions = const {
    SceneActionKind.execute,
    SceneActionKind.interrupt,
  },
}) => Scene(
  id: 4,
  caption: 's',
  location: const Location(id: 1, caption: 'Home'),
  enabled: enabled,
  actions: actions,
  state: state,
);

void main() {
  late FakeSceneRepository repo;
  setUp(() => repo = FakeSceneRepository());

  group('ListScenes', () {
    test('returns the repository list', () async {
      repo.scenes = [scene()];
      expect(await ListScenes(repo)(), repo.scenes);
    });

    test('lets a domain error through', () async {
      repo.error = const NotReachable('x');
      await expectLater(ListScenes(repo)(), throwsA(isA<NotReachable>()));
    });
  });
}
