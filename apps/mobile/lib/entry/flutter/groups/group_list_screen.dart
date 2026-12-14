import 'package:flutter/material.dart';

import '../../../domain/entities/channel_group.dart';
import '../channel_texts.dart';
import '../error_banner.dart';
import '../ui/confirm_action.dart';
import '../ui/group_card.dart';
import '../ui/layout.dart';
import 'group_list_controller.dart';

/// Groups grouped by location. Polls while it is the top route and shown.
/// The caller owns [controller] and must dispose it.
class GroupListScreen extends StatefulWidget {
  const GroupListScreen({
    super.key,
    required this.controller,
    this.routeObserver,
    this.onSignOut,
  });

  final GroupListController controller;

  /// The app's observer; without it the screen counts as always on top.
  final RouteObserver<ModalRoute<void>>? routeObserver;

  /// Shows a sign-out action in the app bar when set.
  final VoidCallback? onSignOut;

  @override
  State<GroupListScreen> createState() => _GroupListScreenState();
}

class _GroupListScreenState extends State<GroupListScreen> {
  GroupListController get _c => widget.controller;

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
        title: const Text('Groups'),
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
        listenable: Listenable.merge([_c, _c.tracker]),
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
    final all = _c.groups;
    if (all == null) {
      return LoadingUnlessBanner(hasBanner: _c.banner != null);
    }
    if (all.isEmpty) {
      return const Center(
        child: Text('No channel groups. Create them in Supla Cloud.'),
      );
    }
    final sections = <int, List<ChannelGroup>>{};
    for (final g in all) {
      sections.putIfAbsent(g.location.id, () => []).add(g);
    }
    return LayoutBuilder(
      builder: (context, box) {
        final columns = gridColumns(wide: isWide(context), width: box.maxWidth);
        return ListView(
          padding: const EdgeInsets.only(bottom: 16),
          children: [
            for (final group in sections.values) ...[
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

  Widget _card(ChannelGroup g) => GroupCard(
    group: g,
    userIcon: _c.icons[g.userIconId],
    pending: _c.tracker.statusOf(g.id),
    actionError: _c.actionError(g.id),
    onAction: (action) async {
      final ok = await confirmSubject(
        context,
        key: ('group', g.id),
        needed: g.function.needsConfirmation(action.kind),
        verb: actionLabel(g.function, action.kind),
        caption: g.caption,
      );
      if (ok && mounted) _c.act(g, action);
    },
  );
}
