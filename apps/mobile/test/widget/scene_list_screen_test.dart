import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/scenes/scene_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/scenes/scene_list_screen.dart';
import 'package:ostoja_mobile/use_cases/interrupt_scene.dart';
import 'package:ostoja_mobile/use_cases/list_scenes.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/run_scene.dart';

import '../unit/use_cases/fake_scene_repository.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _Icons implements LoadUserIcons {
  @override
  Future<Map<int, UserIcon>> call(Iterable<int?> ids) async => {
    5: UserIcon(id: 5, images: [_png]),
  };
}

const _home = Location(id: 1, caption: 'Home');
const _garage = Location(id: 2, caption: 'Garage');

Scene _scene(
  int id,
  String caption, {
  Location location = _home,
  bool enabled = true,
  SceneState state = const SceneIdle(),
  int? iconId,
}) => Scene(
  id: id,
  caption: caption,
  location: location,
  enabled: enabled,
  actions: const {SceneActionKind.execute, SceneActionKind.interrupt},
  state: state,
  userIconId: iconId,
);

void main() {
  late FakeSceneRepository repo;
  late SceneListController controller;

  setUp(() {
    repo = FakeSceneRepository();
    controller = SceneListController(
      listScenes: ListScenes(repo),
      runScene: RunScene(repo),
      interruptScene: InterruptScene(repo),
      loadUserIcons: _Icons(),
      onUnauthorized: (_) {},
    );
  });

  tearDown(() => controller.dispose());

  Future<void> show(
    WidgetTester tester,
    List<Scene> scenes, {
    double? width,
  }) async {
    if (width != null) {
      tester.view.physicalSize = Size(width, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    repo.scenes = scenes;
    await controller.poll.refreshNow();
    controller.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(home: SceneListScreen(controller: controller)),
    );
    await tester.pump();
    await tester.pump();
  }

  for (final (width, columns) in [
    (359.0, 2),
    (599.0, 2),
    (600.0, 3),
    (839.0, 3),
    (840.0, 3),
    (900.0, 3),
    (1600.0, 6),
  ]) {
    testWidgets('$columns columns at $width dp', (tester) async {
      await show(tester, [
        for (var i = 1; i <= 6; i++) _scene(i, 'Scene$i'),
      ], width: width);
      final tops = {
        for (var i = 1; i <= 6; i++)
          tester.getTopLeft(find.byKey(Key('scene-card-$i'))).dy,
      };
      expect(tops.length, 6 ~/ columns);
    });
  }

  testWidgets('scenes are in sections by location', (tester) async {
    await show(tester, [
      _scene(1, 'Evening'),
      _scene(2, 'Gate', location: _garage),
    ]);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Garage'), findsOneWidget);
    expect(find.text('Evening'), findsOneWidget);
    expect(find.text('Gate'), findsOneWidget);
  });

  testWidgets('an empty list says where to create scenes', (tester) async {
    await show(tester, []);
    expect(find.text('No scenes. Create them in Supla Cloud.'), findsOneWidget);
  });

  testWidgets('Run asks first; Cancel sends nothing, Run sends once', (
    tester,
  ) async {
    await show(tester, [_scene(1, 'Evening')]);
    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    expect(find.text('Run Evening?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.executed, isEmpty);

    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(of: find.byType(AlertDialog), matching: find.text('Run')),
    );
    await tester.pumpAndSettle();
    expect(repo.executed, [1]);
  });

  testWidgets('a running scene counts down and offers only Stop', (
    tester,
  ) async {
    await show(tester, [
      _scene(
        1,
        'Evening',
        state: const SceneRunning(left: Duration(seconds: 65)),
      ),
    ]);
    expect(find.text('Running · 1:05 left'), findsOneWidget);
    expect(find.text('Run'), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Running · 1:00 left'), findsOneWidget);
    await tester.pump(const Duration(seconds: 61));
    expect(find.text('Finishing…'), findsOneWidget);
  });

  testWidgets('a new poll replaces the countdown base', (tester) async {
    await show(tester, [
      _scene(
        1,
        'Evening',
        state: const SceneRunning(left: Duration(seconds: 65)),
      ),
    ]);
    await tester.pump(const Duration(seconds: 5));
    repo.scenes = [
      _scene(
        1,
        'Evening',
        state: const SceneRunning(left: Duration(seconds: 30)),
      ),
    ];
    await controller.poll.refreshNow();
    await tester.pump();
    expect(find.text('Running · 0:30 left'), findsOneWidget);
  });

  testWidgets('a running scene with unknown time reads "Running"', (
    tester,
  ) async {
    await show(tester, [_scene(1, 'Evening', state: const SceneRunning())]);
    expect(find.text('Running'), findsOneWidget);
  });

  testWidgets('Stop sends INTERRUPT without a dialog', (tester) async {
    await show(tester, [_scene(1, 'Evening', state: const SceneRunning())]);
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repo.interrupted, [1]);
  });

  testWidgets('a disabled scene has no Run, and Stop only while running', (
    tester,
  ) async {
    await show(tester, [
      _scene(1, 'Evening', enabled: false),
      _scene(2, 'Night', enabled: false, state: const SceneRunning()),
    ]);
    expect(find.text('Disabled'), findsNWidgets(2));
    expect(find.text('Run'), findsNothing);
    expect(find.text('Stop'), findsOneWidget);
  });

  testWidgets('a rejected action shows its message on the card', (
    tester,
  ) async {
    await show(tester, [_scene(1, 'Evening', state: const SceneRunning())]);
    repo.error = const ActionRejected('Scene is busy');
    await tester.tap(find.text('Stop'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Scene is busy'), findsOneWidget);
  });

  testWidgets('a user icon shows its image, else the built-in icon', (
    tester,
  ) async {
    await show(tester, [_scene(1, 'Evening'), _scene(2, 'Night', iconId: 5)]);
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
  });
}
