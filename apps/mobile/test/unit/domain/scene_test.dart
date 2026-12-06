import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';

Scene _scene({
  bool enabled = true,
  SceneState state = const SceneIdle(),
  Set<SceneActionKind> actions = const {
    SceneActionKind.execute,
    SceneActionKind.interrupt,
  },
}) => Scene(
  id: 1,
  caption: 'S',
  location: const Location(id: 1, caption: 'Home'),
  enabled: enabled,
  actions: actions,
  state: state,
);

void main() {
  const running = SceneRunning(left: Duration(seconds: 5));

  group('canRun', () {
    test('is true when enabled, idle and offering execute', () {
      expect(_scene().canRun, isTrue);
    });
    test('is false when disabled, running or without execute', () {
      expect(_scene(enabled: false).canRun, isFalse);
      expect(_scene(state: running).canRun, isFalse);
      expect(_scene(actions: {SceneActionKind.interrupt}).canRun, isFalse);
    });
  });

  group('canStop', () {
    test('is true when running and offering interrupt', () {
      expect(_scene(state: running).canStop, isTrue);
    });
    test('is false when idle or without interrupt', () {
      expect(_scene().canStop, isFalse);
      expect(
        _scene(state: running, actions: {SceneActionKind.execute}).canStop,
        isFalse,
      );
    });
    test('is true for a disabled running scene', () {
      expect(_scene(enabled: false, state: running).canStop, isTrue);
    });
  });

  test('SceneRunning left may be null', () {
    expect(const SceneRunning().left, isNull);
  });
}
