import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/ui/channel_screen.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

import '../support/channel_actions.dart';

class FakeRepo implements ChannelRepository, UserIconRepository {
  final channels = [
    Channel(
      id: 5,
      caption: 'Main meter',
      location: Location(id: 1, caption: 'Home'),
      function: ChannelFunction.electricityMeter,
      state: ElectricityMeterState(phases: []),
      online: true,
      actions: actionsFor(ChannelFunction.electricityMeter),
    ),
  ];
  int stateCalls = 0;

  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async => {};

  @override
  Future<List<Channel>> listChannels() async => channels;

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  ) async {
    stateCalls++;
    return {for (final c in channels) c.id: (state: c.state, online: c.online)};
  }

  @override
  Future<void> rename(int channelId, String caption) async =>
      throw UnimplementedError();

  @override
  Future<void> saveSchedule(int channelId, WeeklySchedule schedule) async =>
      throw UnimplementedError();

  @override
  Future<void> execute(int channelId, ChannelAction action) async {}
}

class _Screen extends StatefulWidget {
  const _Screen(this.list, this.channelId);

  final ChannelListController list;
  final int channelId;

  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> with ChannelScreenState<_Screen> {
  @override
  ChannelListController get list => widget.list;

  @override
  int get channelId => widget.channelId;

  @override
  Widget build(BuildContext context) => Text(channel?.caption ?? 'none');
}

void main() {
  late FakeRepo repo;
  late PendingTracker tracker;
  late ChannelListController controller;

  setUp(() {
    repo = FakeRepo();
    tracker = PendingTracker();
    controller = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      loadUserIcons: LoadUserIcons(repo),
      executeAction: ExecuteChannelAction(repo),
      setTemperature: SetThermostatTemperature(repo),
      renameChannel: RenameChannel(repo),
      saveSchedule: SaveSchedule(repo),
      tracker: tracker,
      onUnauthorized: (_) {},
    );
  });

  Future<void> pumpScreen(WidgetTester tester, int id) async {
    await controller.poll.refreshNow();
    controller.poll.onCovered();
    repo.stateCalls = 0;
    await tester.pumpWidget(MaterialApp(home: _Screen(controller, id)));
  }

  // Disposes before the test ends: pending timers fail the test otherwise.
  Future<void> end(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    controller.dispose();
    tracker.dispose();
  }

  testWidgets('channel is the one with the id from list.channels', (
    tester,
  ) async {
    await pumpScreen(tester, 5);
    expect(find.text('Main meter'), findsOneWidget);
    await end(tester);
  });

  testWidgets('channel is null when the id is absent', (tester) async {
    await pumpScreen(tester, 99);
    expect(find.text('none'), findsOneWidget);
    await end(tester);
  });

  testWidgets('puts polling on the top route once after the first frame', (
    tester,
  ) async {
    await pumpScreen(tester, 5);
    expect(repo.stateCalls, 1);
    await tester.pump(const Duration(seconds: 10));
    expect(repo.stateCalls, 2);
    await end(tester);
  });
}
