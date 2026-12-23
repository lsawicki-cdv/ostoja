import 'package:flutter/material.dart';

import '../ui/layout.dart';
import 'manage_list_screen.dart';
import 'manage_views.dart';

/// One item of a management view, found by [id] in the refreshed list.
class ManageDetailScreen<T> extends StatelessWidget {
  const ManageDetailScreen({
    super.key,
    required this.view,
    required this.load,
    required this.onUnauthorized,
    this.routeObserver,
    required this.id,
    this.initial,
    required this.onOpenLink,
  });

  final ManageView<T> view;
  final Future<List<T>> Function() load;
  final void Function(String reason) onUnauthorized;

  /// The app's observer; without it the screen counts as always on top.
  final RouteObserver<ModalRoute<void>>? routeObserver;

  final int id;

  /// The items of the list the screen was opened from.
  final List<T>? initial;

  final void Function(ManageLink link) onOpenLink;

  @override
  Widget build(BuildContext context) => ManageFrame<T>(
    title: view.title,
    load: load,
    onUnauthorized: onUnauthorized,
    routeObserver: routeObserver,
    initial: initial,
    content: (items, {required loaded}) {
      final item = items?.where((i) => view.id(i) == id).firstOrNull;
      if (item != null) return _item(context, item);
      if (!loaded) return null;
      return const [
        Padding(
          padding: EdgeInsets.all(sidePadding),
          child: Text(
            'This item is no longer in the account.',
            textAlign: TextAlign.center,
          ),
        ),
      ];
    },
  );

  List<Widget> _item(BuildContext context, T item) {
    final text = Theme.of(context).textTheme;
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;
    final name = view.name(item);
    final rows = view.rows(item);
    return [
      // Some views have the name as their first row too.
      if (rows.firstOrNull?.value != name)
        _Heading(name, style: text.headlineSmall),
      for (final row in rows)
        MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: sidePadding,
              vertical: gap,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  row.label,
                  style: text.labelMedium?.copyWith(color: muted),
                ),
                Text(row.value, style: text.bodyLarge),
              ],
            ),
          ),
        ),
      for (final section in view.sections(item)) ...[
        _Heading(section.title, style: text.titleMedium),
        for (final link in section.links)
          ListTile(
            leading: Icon(link.icon),
            title: Text(link.caption),
            trailing: link.kind == null
                ? null
                : const Icon(Icons.chevron_right),
            onTap: link.kind == null ? null : () => onOpenLink(link),
          ),
      ],
    ];
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {required this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      sidePadding,
      sidePadding,
      sidePadding,
      gap,
    ),
    child: Semantics(header: true, child: Text(text, style: style)),
  );
}
