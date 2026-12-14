import 'package:flutter/material.dart';

import '../../../domain/entities/scene.dart';
import '../error_banner.dart';
import '../ui/layout.dart';
import '../ui/confirm_action.dart';
import '../ui/scene_card.dart';
import 'scene_list_controller.dart';

/// Scenes grouped by location. Polls while it is the top route and shown.
/// The caller owns [controller] and must dispose it.
class SceneListScreen extends StatefulWidget {
  const SceneListScreen({
    super.key,
    required this.controller,
    this.routeObserver,
    this.onSignOut,
  });

  final SceneListController controller;

  /// The app's observer; without it the screen counts as always on top.
  final RouteObserver<ModalRoute<void>>? routeObserver;

  /// Shows a sign-out action in the app bar when set.
  final VoidCallback? onSignOut;

  @override
  State<SceneListScreen> createState() => _SceneListScreenState();
}

class _SceneListScreenState extends State<SceneListScreen> {
  SceneListController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _c.poll.bindLifecycle();
    if (widget.routeObserver == null) _c.poll.onTopRoute();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (widget.routeObserver != null && route != null) {
      widget.routeObserver!.subscribe(_c.poll, route);
    }
  }

  @override
  void dispose() {
    widget.routeObserver?.unsubscribe(_c.poll);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scenes'),
        actions: [
          if (widget.onSignOut != null)
            IconButton(
              icon: const Icon(Icons.logout),
              tooltip: 'Sign out',
              onPressed: widget.onSignOut,
            ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) => Column(
          children: [
            if (_c.banner != null) ErrorBanner(message: _c.banner!),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final scenes = _c.scenes;
    if (scenes == null) {
      return LoadingUnlessBanner(hasBanner: _c.banner != null);
    }
    if (scenes.isEmpty) {
      return const Center(
        child: Text('No scenes. Create them in Supla Cloud.'),
      );
    }
    final groups = <int, List<Scene>>{};
    for (final s in scenes) {
      groups.putIfAbsent(s.location.id, () => []).add(s);
    }
    return LayoutBuilder(
      builder: (context, box) {
        final columns = gridColumns(wide: isWide(context), width: box.maxWidth);
        return ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            for (final group in groups.values) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  group.first.location.caption,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              for (var i = 0; i < group.length; i += columns)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (var j = 0; j < columns; j++) ...[
                          if (j > 0) const SizedBox(width: 8),
                          Expanded(
                            child: i + j < group.length
                                ? _card(group[i + j])
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ],
        );
      },
    );
  }

  Widget _card(Scene s) => SceneCard(
    scene: s,
    userIcon: _c.icons[s.userIconId],
    actionError: _c.actionError(s.id),
    onRun: () async {
      final ok = await confirmSubject(
        context,
        key: ('scene', s.id),
        needed: true,
        verb: 'Run',
        caption: s.caption,
      );
      if (ok && mounted) _c.run(s);
    },
    onStop: () => _c.stop(s),
  );
}
