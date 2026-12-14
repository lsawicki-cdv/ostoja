import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../error_banner.dart';
import '../ui/channel_card.dart';
import '../ui/confirm_action.dart';
import '../ui/layout.dart';
import '../ui/rename_dialog.dart';
import 'channel_list_controller.dart';

/// Channels grouped by location. Polls while it is the top route.
/// The caller owns [controller] and must dispose it.
class ChannelListScreen extends StatefulWidget {
  const ChannelListScreen({
    super.key,
    required this.controller,
    required this.onOpenThermostat,
    required this.onOpenMeter,
    this.onOpenHistory,
    this.onOpenCover,
    this.onOpenLight,
    this.routeObserver,
    this.onSignOut,
  });

  final ChannelListController controller;
  final void Function(Channel channel) onOpenThermostat;
  final void Function(Channel channel) onOpenMeter;
  final void Function(Channel channel)? onOpenHistory;
  final void Function(Channel channel)? onOpenCover;
  final void Function(Channel channel)? onOpenLight;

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
            if (_c.banner != null) ErrorBanner(message: _c.banner!),
            Expanded(child: _body()),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final channels = _c.channels;
    if (channels == null) {
      return LoadingUnlessBanner(hasBanner: _c.banner != null);
    }
    final groups = <int, List<Channel>>{};
    for (final ch in channels) {
      groups.putIfAbsent(ch.location.id, () => []).add(ch);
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
              for (final row in _rows(group, columns))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final (i, ch) in row.indexed) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Expanded(child: _card(ch)),
                        ],
                        // Keeps a short last row at the column width.
                        if (!hasButtonRow(row.first))
                          for (var i = row.length; i < columns; i++) ...[
                            const SizedBox(width: 8),
                            const Spacer(),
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

  /// Rows of [columns] cards; a card with buttons takes a row of its own.
  List<List<Channel>> _rows(List<Channel> group, int columns) {
    final rows = <List<Channel>>[];
    var row = <Channel>[];
    for (final ch in group) {
      if (hasButtonRow(ch)) {
        if (row.isNotEmpty) rows.add(row);
        rows.add([ch]);
        row = [];
      } else {
        row.add(ch);
        if (row.length == columns) {
          rows.add(row);
          row = [];
        }
      }
    }
    if (row.isNotEmpty) rows.add(row);
    return rows;
  }

  Widget _card(Channel ch) => ChannelCard(
    channel: ch,
    userIcon: _c.icons[ch.userIconId],
    pending: _c.tracker.statusOf(ch.id),
    actionError: _c.actionError(ch.id),
    onAction: (a) async {
      if (await confirmAction(context, ch, a) && mounted) _c.act(ch, a);
    },
    onLongPress: () => _showSheet(ch),
    onOpenThermostat: () => widget.onOpenThermostat(ch),
    onOpenMeter: () => widget.onOpenMeter(ch),
    onOpenHistory: widget.onOpenHistory == null
        ? null
        : () => widget.onOpenHistory!(ch),
    onOpenCover: widget.onOpenCover == null
        ? null
        : () => widget.onOpenCover!(ch),
    onOpenLight: widget.onOpenLight == null
        ? null
        : () => widget.onOpenLight!(ch),
  );

  Future<void> _showSheet(Channel ch) async {
    final rename = await showModalBottomSheet<bool>(
      context: context,
      builder: (sheet) => SafeArea(
        child: ListTile(
          leading: const Icon(Icons.edit),
          title: const Text('Rename'),
          onTap: () => Navigator.of(sheet).pop(true),
        ),
      ),
    );
    if (rename != true || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => RenameDialog(
        caption: ch.caption,
        onSave: (caption) => _c.rename(ch, caption),
      ),
    );
  }
}
