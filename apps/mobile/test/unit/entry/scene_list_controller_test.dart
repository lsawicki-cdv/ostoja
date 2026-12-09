import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/scenes/scene_list_controller.dart';
import 'package:ostoja_mobile/use_cases/interrupt_scene.dart';
import 'package:ostoja_mobile/use_cases/list_scenes.dart';
import 'package:ostoja_mobile/use_cases/run_scene.dart';

import '../use_cases/fake_scene_repository.dart';
import 'channel_list_controller_test.dart' show FakeLoadIcons, settle;

Scene scene(int id, {int? iconId, SceneState state = const SceneIdle()}) =>
    Scene(
      id: id,
      caption: 's$id',
      location: const Location(id: 1, caption: 'Home'),
      enabled: true,
      actions: const {SceneActionKind.execute, SceneActionKind.interrupt},
      state: state,
      userIconId: iconId,
    );

void main() {
  late FakeSceneRepository repo;
  late FakeLoadIcons icons;
  late SceneListController controller;
  late List<String> unauthorized;

  setUp(() {
    repo = FakeSceneRepository()..scenes = [scene(1, iconId: 5)];
    icons = FakeLoadIcons();
    unauthorized = [];
    controller = SceneListController(
      listScenes: ListScenes(repo),
      runScene: RunScene(repo),
      interruptScene: InterruptScene(repo),
      loadUserIcons: icons,
      onUnauthorized: unauthorized.add,
    );
    controller.poll.onCovered();
  });

  tearDown(() => controller.dispose());

  Future<void> refresh() async {
    try {
      await controller.poll.refreshNow();
    } on DomainError {
      // Shown as the banner.
    }
    await settle();
  }

  test('the poll starts hidden: no load until the tab is shown', () async {
    controller.poll.onTopRoute();
    await settle();
    expect(controller.scenes, isNull);
    controller.poll.onTabShown();
    await settle();
    expect(controller.scenes, hasLength(1));
  });

  test('each poll loads the whole list', () async {
    await refresh();
    expect(controller.scenes!.single.id, 1);
    repo.scenes = [scene(1), scene(2)];
    await refresh();
    expect(controller.scenes, hasLength(2));
  });

  test('banner on NotReachable and ServerError, cleared by a poll', () async {
    repo.error = const NotReachable('x');
    await refresh();
    expect(controller.banner, cannotReachBanner);
    repo.error = const ServerError('x');
    await refresh();
    expect(controller.banner, serverErrorBanner);
    repo.error = null;
    await refresh();
    expect(controller.banner, isNull);
  });

  test('Unauthorized calls onUnauthorized with its message', () async {
    repo.error = const Unauthorized('token revoked');
    await refresh();
    expect(unauthorized, ['token revoked']);
  });

  test('run calls RunScene, then refreshes', () async {
    await refresh();
    repo.scenes = [scene(1, state: const SceneRunning())];
    await controller.run(controller.scenes!.single);
    expect(repo.executed, [1]);
    expect(controller.scenes!.single.state, isA<SceneRunning>());
  });

  test('stop calls InterruptScene, then refreshes', () async {
    repo.scenes = [scene(1, state: const SceneRunning())];
    await refresh();
    repo.scenes = [scene(1)];
    await controller.stop(controller.scenes!.single);
    expect(repo.interrupted, [1]);
    expect(controller.scenes!.single.state, isA<SceneIdle>());
  });

  test(
    'a rejected action sets actionError, a later success clears it',
    () async {
      await refresh();
      repo.error = const ActionRejected('busy');
      await controller.run(controller.scenes!.single);
      expect(controller.actionError(1), 'busy');
      expect(controller.banner, isNull);
      repo.error = null;
      await controller.run(controller.scenes!.single);
      expect(controller.actionError(1), isNull);
    },
  );

  test('icons load after the first load with the list ids, once', () async {
    repo.scenes = [scene(1, iconId: 5), scene(2)];
    await refresh();
    expect(icons.asked.single, [5, null]);
    expect(controller.icons.keys, {5});
    await refresh();
    expect(icons.calls, 1);
  });

  test('a failed icon load is retried once after the next poll', () async {
    icons.failures.addAll([const NotReachable('x'), const NotReachable('x')]);
    await refresh();
    expect(icons.calls, 1);
    expect(controller.banner, isNull);
    await refresh();
    expect(icons.calls, 2);
    await refresh();
    expect(icons.calls, 2);
    expect(controller.banner, isNull);
  });
}
