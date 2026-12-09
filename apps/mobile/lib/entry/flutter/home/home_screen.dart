import 'package:flutter/material.dart';

import '../poll_controller.dart';

/// The signed-in home: Channels, Groups, Scenes and Schedules behind a navigation bar.
/// Only the selected tab's poll runs. The caller owns the tabs and polls.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.channels,
    required this.groups,
    required this.scenes,
    required this.schedules,
    required this.channelsPoll,
    required this.groupsPoll,
    required this.scenesPoll,
    required this.schedulesPoll,
  });

  final Widget channels;
  final Widget groups;
  final Widget scenes;
  final Widget schedules;
  final PollController channelsPoll;
  final PollController groupsPoll;
  final PollController scenesPoll;
  final PollController schedulesPoll;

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
    _polls[_selected].onTabHidden();
    _polls[index].onTabShown();
    setState(() => _selected = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selected,
        // IndexedStack keeps hidden tabs' tickers (spinners) running.
        children: [
          for (final (i, tab) in [
            widget.channels,
            widget.groups,
            widget.scenes,
            widget.schedules,
          ].indexed)
            TickerMode(enabled: i == _selected, child: tab),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selected,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            selectedIcon: Icon(Icons.dashboard),
            label: 'Channels',
          ),
          NavigationDestination(
            icon: Icon(Icons.workspaces_outlined),
            selectedIcon: Icon(Icons.workspaces),
            label: 'Groups',
          ),
          NavigationDestination(
            icon: Icon(Icons.play_circle_outline),
            selectedIcon: Icon(Icons.play_circle),
            label: 'Scenes',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule),
            label: 'Schedules',
          ),
        ],
      ),
    );
  }
}
