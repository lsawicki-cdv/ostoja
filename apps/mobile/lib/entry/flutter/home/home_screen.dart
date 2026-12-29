import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../management/management_banner.dart';
import '../management/management_lock.dart';
import '../poll_controller.dart';
import '../ui/layout.dart';

/// The signed-in home: Channels, Groups, Scenes, Schedules and Manage behind a navigation bar, or a rail in a wide
/// window. Only the selected tab's poll runs; Manage has none. The caller owns the tabs, polls and lock.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.channels,
    required this.groups,
    required this.scenes,
    required this.schedules,
    required this.manage,
    required this.channelsPoll,
    required this.groupsPoll,
    required this.scenesPoll,
    required this.schedulesPoll,
    required this.management,
  });

  final Widget channels;
  final Widget groups;
  final Widget scenes;
  final Widget schedules;
  final Widget manage;
  final PollController channelsPoll;
  final PollController groupsPoll;
  final PollController scenesPoll;
  final PollController schedulesPoll;
  final ManagementLock management;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selected = 0;

  List<PollController> get _polls => [
    widget.channelsPoll,
    widget.groupsPoll,
    widget.scenesPoll,
    widget.schedulesPoll,
  ];

  void _select(int index) {
    if (index == _selected) return;
    // Manage, the last tab, has no poll.
    _polls.elementAtOrNull(_selected)?.onTabHidden();
    _polls.elementAtOrNull(index)?.onTabShown();
    setState(() => _selected = index);
  }

  static const _destinations = [
    (Icons.dashboard_outlined, Icons.dashboard, 'Channels'),
    (Icons.workspaces_outlined, Icons.workspaces, 'Groups'),
    (Icons.play_circle_outline, Icons.play_circle, 'Scenes'),
    (Icons.schedule_outlined, Icons.schedule, 'Schedules'),
    (Icons.tune, Icons.tune, 'Manage'),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    final tabs = IndexedStack(
      index: _selected,
      // IndexedStack keeps hidden tabs' tickers (spinners) running.
      children: [
        for (final (i, tab) in [
          widget.channels,
          widget.groups,
          widget.scenes,
          widget.schedules,
          widget.manage,
        ].indexed)
          TickerMode(enabled: i == _selected, child: tab),
      ],
    );
    // Always in the tree, so that the tabs keep their place and state.
    final banner = ManagementBanner(lock: widget.management, wide: wide);
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            Stack(
              children: [
                NavigationRail(
                  // Five destinations are taller than a landscape phone.
                  scrollable: true,
                  selectedIndex: _selected,
                  onDestinationSelected: _select,
                  labelType: NavigationRailLabelType.all,
                  destinations: [
                    for (final (icon, selectedIcon, label) in _destinations)
                      NavigationRailDestination(
                        icon: Icon(icon),
                        selectedIcon: Icon(selectedIcon),
                        label: Text(label),
                      ),
                  ],
                ),
                // The app bars turn the status bar's icons white, and the rail's
                // own background is too light for them.
                if (MediaQuery.paddingOf(context).top case final top
                    when top > 0)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: top,
                    child: IgnorePointer(
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context).appBarTheme.backgroundColor,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Expanded(
              child: Column(
                children: [
                  Expanded(
                    // The unlocked banner takes the bottom inset over from the tabs.
                    child: ListenableBuilder(
                      listenable: widget.management,
                      builder: (context, child) => MediaQuery.removePadding(
                        context: context,
                        removeBottom: widget.management.session != null,
                        child: child!,
                      ),
                      child: tabs,
                    ),
                  ),
                  banner,
                ],
              ),
            ),
          ],
        ),
      );
    }
    return Scaffold(
      body: tabs,
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          banner,
          // Five labels: more large text than this wraps them on a narrow phone.
          MediaQuery.withClampedTextScaling(
            maxScaleFactor: math.max(1, MediaQuery.sizeOf(context).width / 320),
            child: NavigationBar(
              selectedIndex: _selected,
              onDestinationSelected: _select,
              destinations: [
                for (final (icon, selectedIcon, label) in _destinations)
                  NavigationDestination(
                    icon: Icon(icon),
                    selectedIcon: Icon(selectedIcon),
                    label: label,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
