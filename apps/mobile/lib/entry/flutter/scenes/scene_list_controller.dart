import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/entities/scene.dart';
import '../../../domain/entities/user_icon.dart';
import '../../../domain/errors/errors.dart';
import '../../../use_cases/interrupt_scene.dart';
import '../../../use_cases/list_scenes.dart';
import '../../../use_cases/load_user_icons.dart';
import '../../../use_cases/run_scene.dart';
import '../channel_texts.dart';
import '../poll_controller.dart';

/// State of the scene list: every poll loads the whole list. The caller owns
/// it and must dispose it, which disposes the poll.
class SceneListController extends ChangeNotifier {
  SceneListController({
    required ListScenes listScenes,
    required RunScene runScene,
    required InterruptScene interruptScene,
    required LoadUserIcons loadUserIcons,
    required this.onUnauthorized,
  }) : _list = listScenes,
       _run = runScene,
       _interrupt = interruptScene,
       _loadIcons = loadUserIcons {
    poll = PollController(_refresh, shown: false);
  }

  final ListScenes _list;
  final RunScene _run;
  final InterruptScene _interrupt;
  final LoadUserIcons _loadIcons;

  /// Called with the reason when the cloud rejects the token.
  final void Function(String reason) onUnauthorized;

  late final PollController poll;

  List<Scene>? _scenes;
  String? _banner;
  final _actionErrors = <int, String>{};
  bool _disposed = false;
  Map<int, UserIcon> _icons = const {};
  // Icon rounds still allowed: the first load and one retry after the next
  // successful poll.
  int _iconRounds = 2;
  bool _loadingIcons = false;

  /// Null until the first load succeeds.
  List<Scene>? get scenes => _scenes;

  Map<int, UserIcon> get icons => Map.unmodifiable(_icons);

  /// Banner text for a failed refresh; null when none.
  String? get banner => _banner;

  /// The message of the last rejected action on [sceneId], if any.
  String? actionError(int sceneId) => _actionErrors[sceneId];

  Future<void> _refresh() async {
    try {
      _scenes = await _list();
      _banner = null;
    } on DomainError catch (e) {
      _handle(e);
      _notify();
      rethrow;
    }
    _notify();
    unawaited(_loadIconsOnce());
  }

  /// Not awaited; errors are never shown, cards keep their built-in icons.
  Future<void> _loadIconsOnce() async {
    if (_iconRounds == 0 || _loadingIcons || _disposed) return;
    _loadingIcons = true;
    _iconRounds--;
    try {
      _icons = await _loadIcons(_scenes!.map((s) => s.userIconId));
      _iconRounds = 0;
    } on Object {
      // Left for the one retry, if any.
    } finally {
      _loadingIcons = false;
    }
    _notify();
  }

  Future<void> run(Scene scene) => _act(scene, () => _run(scene));

  Future<void> stop(Scene scene) => _act(scene, () => _interrupt(scene));

  Future<void> _act(Scene scene, Future<void> Function() action) async {
    _actionErrors.remove(scene.id);
    try {
      await action();
    } on ActionRejected catch (e) {
      _actionErrors[scene.id] = e.message;
      _notify();
      return;
    } on DomainError catch (e) {
      _handle(e);
      _notify();
      return;
    }
    _notify();
    await poll.refreshNow();
  }

  void _handle(DomainError e) {
    switch (e) {
      case Unauthorized():
        poll.onCovered();
        onUnauthorized(e.message);
      case NotReachable():
        _banner = cannotReachBanner;
      case ServerError():
        _banner = serverErrorBanner;
      case ActionRejected() ||
          Conflict() ||
          LiveRefused() ||
          LiveProtocolError():
        break; // Shown by the caller; the switch must be exhaustive.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    poll.dispose();
    super.dispose();
  }
}
