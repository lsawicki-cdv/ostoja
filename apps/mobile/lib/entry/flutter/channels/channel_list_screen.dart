import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import 'channel_list_controller.dart';
import 'channel_tile.dart';

/// Channels grouped by location. Polls while it is the top route.
/// The caller owns [controller] and must dispose it.
class ChannelListScreen extends StatefulWidget {
  const ChannelListScreen({
    super.key,
    required this.controller,
    required this.onOpenThermostat,
    this.routeObserver,
    this.onSignOut,
  });

  final ChannelListController controller;
  final void Function(Channel channel) onOpenThermostat;

  /// The app's observer; without it the screen counts as always on top.
  final RouteObserver<ModalRoute<void>>? routeObserver;

  /// Shows a sign-out action in the app bar when set.
  final VoidCallback? onSignOut;

  @override
  State<ChannelListScreen> createState() => _ChannelListScreenState();
}

class _ChannelListScreenState extends State<ChannelListScreen> {
  ChannelListController get _c => widget.controller;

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
        title: const Text('Channels'),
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
            if (_c.banner != null)
              MaterialBanner(
                key: const Key('error-banner'),
                content: Text(_c.banner!),
                actions: const [SizedBox.shrink()],
              ),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final channels = _c.channels;
    if (channels == null) {
      return _c.banner == null
          ? const Center(child: CircularProgressIndicator())
          : const SizedBox.shrink();
    }
    final groups = <int, List<Channel>>{};
    for (final ch in channels) {
      groups.putIfAbsent(ch.location.id, () => []).add(ch);
    }
    return ListView(
      children: [
        for (final group in groups.values) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text(
              group.first.location.caption,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final ch in group)
            ChannelTile(
              key: ValueKey(ch.id),
              channel: ch,
              pending: _c.tracker.statusOf(ch.id),
              actionError: _c.actionError(ch.id),
              onAction: (a) => _c.act(ch, a),
              onOpenThermostat: () => widget.onOpenThermostat(ch),
            ),
        ],
      ],
    );
  }
}
