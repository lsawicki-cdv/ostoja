import 'package:flutter/material.dart';

import '../error_banner.dart';
import '../ui/layout.dart';
import 'manage_list_controller.dart';
import 'manage_views.dart';

/// The items of one management view.
class ManageListScreen<T> extends StatelessWidget {
  const ManageListScreen({
    super.key,
    required this.view,
    required this.load,
    required this.onUnauthorized,
    this.routeObserver,
    required this.onOpen,
  });

  final ManageView<T> view;
  final Future<List<T>> Function() load;
  final void Function(String reason) onUnauthorized;

  /// The app's observer; without it the screen counts as always on top.
  final RouteObserver<ModalRoute<void>>? routeObserver;

  /// The tapped item and the list it is in.
  final void Function(T item, List<T> items) onOpen;

  @override
  Widget build(BuildContext context) => ManageFrame<T>(
    title: view.title,
    load: load,
    onUnauthorized: onUnauthorized,
    routeObserver: routeObserver,
    content: (items, {required loaded}) {
      if (items == null) return null;
      if (items.isEmpty) {
        return [
          Padding(
            padding: const EdgeInsets.all(sidePadding),
            child: Text(view.emptyText, textAlign: TextAlign.center),
          ),
        ];
      }
      return [for (final item in items) _row(item, items)];
    },
  );

  Widget _row(T item, List<T> items) {
    final status = view.status(item);
    return ListTile(
      leading: Icon(view.icon),
      title: Text(view.name(item)),
      subtitle: status == null ? null : Text(status),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => onOpen(item, items),
    );
  }
}

/// What the list and detail screens share: the controller, which polls while
/// the screen is the top route, the app bar, the banner and the refreshable
/// body.
class ManageFrame<T> extends StatefulWidget {
  const ManageFrame({
    super.key,
    required this.title,
    required this.load,
    required this.onUnauthorized,
    this.routeObserver,
    this.initial,
    required this.content,
  });

  final String title;
  final Future<List<T>> Function() load;
  final void Function(String reason) onUnauthorized;
  final RouteObserver<ModalRoute<void>>? routeObserver;
  final List<T>? initial;

  /// The body for the current items; null while there is nothing to show yet.
  final List<Widget>? Function(List<T>? items, {required bool loaded}) content;

  @override
  State<ManageFrame<T>> createState() => _ManageFrameState<T>();
}

class _ManageFrameState<T> extends State<ManageFrame<T>> {
  late final ManageListController<T> _c;

  @override
  void initState() {
    super.initState();
    _c = ManageListController<T>(
      load: widget.load,
      onUnauthorized: widget.onUnauthorized,
      initial: widget.initial,
    );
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
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
            onPressed: _c.refresh,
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
    final children = widget.content(_c.items, loaded: _c.loaded);
    if (children == null) {
      return LoadingUnlessBanner(hasBanner: _c.banner != null);
    }
    return WideCap(
      child: RefreshIndicator(
        onRefresh: _c.refresh,
        child: ListView(
          // A short or empty body can be pulled too.
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 16),
          children: children,
        ),
      ),
    );
  }
}
