import 'package:flutter/material.dart';

import '../../../domain/entities/cloud_schedule.dart';
import '../channel_texts.dart';
import '../error_banner.dart';
import '../ui/layout.dart';
import '../ui/cloud_schedule_card.dart';
import '../ui/confirm_action.dart';
import 'cloud_schedule_list_controller.dart';

/// Schedules in sections per target. Polls while it is the top route and
/// shown. The caller owns [controller] and must dispose it.
class CloudScheduleListScreen extends StatefulWidget {
  const CloudScheduleListScreen({
    super.key,
    required this.controller,
    this.routeObserver,
    this.onSignOut,
    this.now = DateTime.now,
  });

  final CloudScheduleListController controller;

  /// The app's observer; without it the screen counts as always on top.
  final RouteObserver<ModalRoute<void>>? routeObserver;

  /// Shows a sign-out action in the app bar when set.
  final VoidCallback? onSignOut;

  /// The clock the card texts are judged against.
  final DateTime Function() now;

  @override
  State<CloudScheduleListScreen> createState() =>
      _CloudScheduleListScreenState();
}

String _targetName(ScheduleTarget t) =>
    t.caption == null || t.caption!.trim().isEmpty
    ? switch (t.kind) {
        ScheduleTargetKind.channel => 'Unnamed channel',
        ScheduleTargetKind.group => 'Unnamed group',
        ScheduleTargetKind.scene => 'Unnamed scene',
      }
    : t.caption!;

IconData _targetIcon(ScheduleTarget t) => switch (t.kind) {
  ScheduleTargetKind.scene => Icons.play_circle_outline,
  _ => t.function == null ? Icons.schedule : builtInIcon(t.function!),
};

class _CloudScheduleListScreenState extends State<CloudScheduleListScreen> {
  CloudScheduleListController get _c => widget.controller;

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
        title: const Text('Schedules'),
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
    final schedules = _c.schedules;
    if (schedules == null) {
      return LoadingUnlessBanner(hasBanner: _c.banner != null);
    }
    if (schedules.isEmpty) {
      return const Center(
        child: Text('No schedules. Create them in Supla Cloud.'),
      );
    }
    final sections = <(ScheduleTargetKind, int), List<CloudSchedule>>{};
    for (final s in schedules) {
      sections.putIfAbsent((s.target.kind, s.target.id), () => []).add(s);
    }
    final ordered = sections.values.toList()
      ..sort((a, b) {
        final byName = _targetName(a.first.target)
            .compareTo(_targetName(b.first.target));
        if (byName != 0) return byName;
        final byKind = a.first.target.kind.index.compareTo(
          b.first.target.kind.index,
        );
        return byKind != 0
            ? byKind
            : a.first.target.id.compareTo(b.first.target.id);
      });
    final now = widget.now();
    return WideCap(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          for (final group in ordered) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: Icon(_targetIcon(group.first.target)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _targetName(group.first.target),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ],
              ),
            ),
            for (final s in _sorted(group))
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: CloudScheduleCard(
                  schedule: s,
                  now: now,
                  busy: _c.busy(s.id),
                  actionError: _c.actionError(s.id),
                  onChanged: (on) => _change(s, on),
                ),
              ),
          ],
        ],
      ),
    );
  }

  List<CloudSchedule> _sorted(List<CloudSchedule> group) =>
      [...group]..sort((a, b) {
        final byCaption = scheduleCaption(a).compareTo(scheduleCaption(b));
        return byCaption != 0 ? byCaption : a.id.compareTo(b.id);
      });

  Future<void> _change(CloudSchedule s, bool on) async {
    if (!on) {
      _c.disable(s);
      return;
    }
    final ok = await confirmSubject(
      context,
      key: ('schedule', s.id),
      needed: true,
      verb: 'Turn on',
      caption: scheduleCaption(s),
      message: 'The cloud will then act on ${_targetName(s.target)} by itself.',
    );
    if (ok && mounted) _c.enable(s);
  }
}
