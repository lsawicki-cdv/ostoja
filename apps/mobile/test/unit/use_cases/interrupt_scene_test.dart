import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/use_cases/interrupt_scene.dart';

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

  group('InterruptScene', () {
    test('interrupts a running scene', () async {
      await InterruptScene(repo)(scene(state: const SceneRunning()));
      expect(repo.interrupted, [4]);
    });

    for (final (name, s) in [
      ('idle', scene()),
      (
        'without interrupt',
        scene(state: const SceneRunning(), actions: {SceneActionKind.execute}),
      ),
    ]) {
      test('refuses a scene that is $name and sends nothing', () async {
        await expectLater(
          InterruptScene(repo)(s),
          throwsA(isA<ActionRejected>()),
        );
        expect(repo.interrupted, isEmpty);
      });
    }
  });
}
