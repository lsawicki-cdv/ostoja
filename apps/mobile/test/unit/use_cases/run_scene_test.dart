import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/run_scene.dart';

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

  group('RunScene', () {
    test('executes a scene that can run, once', () async {
      await RunScene(repo)(scene());
      expect(repo.executed, [4]);
    });

    for (final (name, s) in [
      ('disabled', scene(enabled: false)),
      ('running', scene(state: const SceneRunning())),
      ('without execute', scene(actions: {SceneActionKind.interrupt})),
    ]) {
      test('refuses a scene that is $name and sends nothing', () async {
        await expectLater(RunScene(repo)(s), throwsA(isA<ActionRejected>()));
        expect(repo.executed, isEmpty);
      });
    }
  });
}
