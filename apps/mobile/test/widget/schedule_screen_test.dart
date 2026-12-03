import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/schedule_grid.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/schedule_screen.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

import '../support/channel_actions.dart';

class _Repo implements ChannelRepository, UserIconRepository {
  List<Channel> channels = [];

  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async => {};

  @override
  Future<List<Channel>> listChannels() async => channels;

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  ) async => {
    for (final c in channels) c.id: (state: c.state, online: c.online),
  };

  @override
  Future<void> rename(int channelId, String caption) async {}

  @override
  Future<void> saveSchedule(int channelId, WeeklySchedule schedule) async {}

  @override
  Future<void> execute(int channelId, ChannelAction action) async {}
}

/// Records the edited schedule; [onCall] decides the outcome.
class _Save extends SaveSchedule {
  _Save(super.repo);

  final saved = <WeeklySchedule>[];
  Future<void> Function()? onCall;

  @override
  Future<void> call(Channel channel, WeeklySchedule edited) async {
    saved.add(edited);
    await onCall?.call();
  }
}

Channel _channel(WeeklySchedule schedule) => Channel(
  id: 7,
  caption: 'Bedroom',
  location: const Location(id: 1, caption: 'Home'),
  function: ChannelFunction.thermostat,
  state: const ThermostatState(
    temperature: 19.5,
    targetTemperature: 21,
    mode: ThermostatMode.heat,
    scheduleRunning: true,
  ),
  online: true,
  actions: actionsFor(ChannelFunction.thermostat),
  temperatureRange: (min: 10.0, max: 25.0),
  schedule: schedule,
);

WeeklySchedule _schedule({List<int>? quarters}) => WeeklySchedule(
  quarters: quarters ?? List.filled(672, 0),
  programs: const {
    1: Program(mode: ThermostatMode.heat, heat: 21.0),
    2: Program(mode: ThermostatMode.heat, heat: 17.0),
  },
  source: Object(),
);

void main() {
  late _Repo repo;
  late _Save save;
  late ChannelListController controller;
  late List<String> signedOut;

  final open = find.byKey(const Key('open'));
  final saveButton = find.byKey(const Key('schedule-save'));
  final cells = find.byKey(const Key('schedule-grid-cells'));

  Future<void> pump(
    WidgetTester tester, {
    WeeklySchedule? schedule,
    Size size = const Size(800, 600),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    repo = _Repo()..channels = [_channel(schedule ?? _schedule())];
    save = _Save(repo);
    signedOut = [];
    controller = ChannelListController(
      listChannels: ListChannels(repo),
      refreshStates: RefreshChannelStates(repo),
      loadUserIcons: LoadUserIcons(repo),
      executeAction: ExecuteChannelAction(repo),
      setTemperature: SetThermostatTemperature(repo),
      renameChannel: RenameChannel(repo),
      saveSchedule: save,
      tracker: PendingTracker(),
      onUnauthorized: signedOut.add,
    );
    addTearDown(controller.dispose);
    await controller.poll.refreshNow();
    controller.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(
        theme: ostojaTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const Key('open'),
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      ScheduleScreen(controller: controller, channelId: 7),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(open);
    await tester.pumpAndSettle();
  }

  // The centre of a quarter ([day] 0 is Monday, [row] 0 is 00:00).
  Offset cell(WidgetTester tester, int day, int row) {
    final rect = tester.getRect(cells);
    return Offset(
      rect.left + rect.width / 7 * (day + 0.5),
      rect.top + rect.height / 96 * (row + 0.5),
    );
  }

  Future<void> brush(WidgetTester tester, int program) async {
    await tester.tap(find.byKey(Key('palette-$program')));
    await tester.pump();
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset to) async {
    final g = await tester.startGesture(from);
    for (var i = 1; i <= 4; i++) {
      await g.moveTo(Offset.lerp(from, to, i / 4)!);
    }
    await g.up();
    await tester.pump();
  }

  bool saveEnabled(WidgetTester tester) =>
      tester.widget<TextButton>(saveButton).onPressed != null;

  Finder runNumber(String n) =>
      find.descendant(of: find.byType(ScheduleGrid), matching: find.text(n));

  testWidgets('keeps the loaded channel and offers Off first', (tester) async {
    await pump(tester);
    final off = tester.widget<ChoiceChip>(find.byKey(const Key('palette-0')));
    expect(off.selected, isTrue);
    expect(find.byKey(const Key('palette-1')), findsOneWidget);
    expect(find.byKey(const Key('palette-2')), findsOneWidget);
    expect(find.byKey(const Key('palette-3')), findsNothing);
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('a tap paints one quarter and enables Save', (tester) async {
    await pump(tester);
    await brush(tester, 1);
    await tester.tapAt(cell(tester, 2, 10));
    await tester.pump();
    expect(saveEnabled(tester), isTrue);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    final quarters = save.saved.single.quarters;
    expect(
      [
        for (var i = 0; i < 672; i++)
          if (quarters[i] != 0) i,
      ],
      [2 * 96 + 10],
    );
    expect(quarters[2 * 96 + 10], 1);
  });

  testWidgets('a drag paints every quarter passed, across days', (
    tester,
  ) async {
    await pump(tester);
    await brush(tester, 2);
    await drag(tester, cell(tester, 0, 20), cell(tester, 2, 20));
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    final quarters = save.saved.single.quarters;
    expect(
      [
        for (var i = 0; i < 672; i++)
          if (quarters[i] != 0) i,
      ],
      [20, 96 + 20, 192 + 20],
    );
  });

  testWidgets('painting back to the loaded schedule disables Save', (
    tester,
  ) async {
    await pump(tester);
    await brush(tester, 1);
    await tester.tapAt(cell(tester, 0, 5));
    await tester.pump();
    await brush(tester, 0);
    await tester.tapAt(cell(tester, 0, 5));
    await tester.pump();
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('a run of 16 pixels or more shows its number, a shorter one '
      'none', (tester) async {
    await pump(tester);
    final rowHeight = tester.getRect(cells).height / 96;
    final tall = (16 / rowHeight).ceil();
    await brush(tester, 1);
    await drag(tester, cell(tester, 0, 10), cell(tester, 0, 10 + tall - 1));
    expect(runNumber('1'), findsOneWidget);
    await brush(tester, 2);
    await drag(tester, cell(tester, 1, 10), cell(tester, 1, 10 + tall - 2));
    expect(runNumber('2'), findsNothing);
  });

  testWidgets('grid cells are excluded from semantics', (tester) async {
    await pump(tester);
    expect(
      find.descendant(of: cells, matching: find.byType(ExcludeSemantics)),
      findsOneWidget,
    );
  });

  testWidgets('the row height fills the space and the grid does not scroll', (
    tester,
  ) async {
    await pump(tester);
    final rect = tester.getRect(cells);
    expect(rect.height / 96, greaterThan(4));
    expect(
      find.descendant(
        of: find.byType(ScheduleGrid),
        matching: find.byType(Scrollable),
      ),
      findsNothing,
    );
  });

  testWidgets('a short screen gets 4 pixel rows and a scrolling grid', (
    tester,
  ) async {
    await pump(tester, size: const Size(800, 300));
    expect(tester.getRect(cells).height, 384);
    expect(
      find.descendant(
        of: find.byType(ScheduleGrid),
        matching: find.byType(Scrollable),
      ),
      findsOneWidget,
    );
  });

  group('on a short screen', () {
    const short = Size(800, 300);

    double offset(WidgetTester tester) => tester
        .state<ScrollableState>(
          find.descendant(
            of: find.byType(ScheduleGrid),
            matching: find.byType(Scrollable),
          ),
        )
        .position
        .pixels;

    testWidgets('two fingers scroll and paint nothing', (tester) async {
      await pump(tester, size: short);
      await brush(tester, 1);
      final a = await tester.startGesture(cell(tester, 1, 10));
      final b = await tester.startGesture(cell(tester, 3, 10));
      await a.moveBy(const Offset(0, -40));
      await b.moveBy(const Offset(0, -40));
      await a.up();
      await b.up();
      await tester.pump();
      expect(offset(tester), greaterThan(0));
      expect(saveEnabled(tester), isFalse);
    });

    testWidgets('lifting one of two fingers paints nothing', (tester) async {
      await pump(tester, size: short);
      await brush(tester, 1);
      final a = await tester.startGesture(cell(tester, 1, 10));
      final b = await tester.startGesture(cell(tester, 3, 10));
      await b.up();
      await a.moveBy(const Offset(30, 0));
      await a.up();
      await tester.pump();
      expect(saveEnabled(tester), isFalse);
    });

    testWidgets('one finger paints and does not scroll', (tester) async {
      await pump(tester, size: short);
      await brush(tester, 1);
      await drag(tester, cell(tester, 0, 5), cell(tester, 0, 8));
      expect(offset(tester), 0);
      expect(saveEnabled(tester), isTrue);
    });
  });

  testWidgets('back with edits asks, Keep editing keeps, Discard pops', (
    tester,
  ) async {
    await pump(tester);
    await brush(tester, 1);
    await tester.tapAt(cell(tester, 0, 5));
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleScreen), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleScreen), findsNothing);
  });

  testWidgets('the system back with edits asks too', (tester) async {
    await pump(tester);
    await brush(tester, 1);
    await tester.tapAt(cell(tester, 0, 5));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsOneWidget);
    expect(find.byType(ScheduleScreen), findsOneWidget);
  });

  testWidgets('back without edits pops at once', (tester) async {
    await pump(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleScreen), findsNothing);
  });

  Future<void> edit(WidgetTester tester) async {
    await brush(tester, 1);
    await tester.tapAt(cell(tester, 0, 5));
    await tester.pump();
  }

  testWidgets('Save disables the screen while it runs and pops on success', (
    tester,
  ) async {
    await pump(tester);
    final gate = Completer<void>();
    save.onCall = () => gate.future;
    await edit(tester);
    await tester.tap(saveButton);
    await tester.pump();
    expect(saveEnabled(tester), isFalse);
    await tester.tap(saveButton, warnIfMissed: false);
    await tester.tapAt(cell(tester, 3, 3));
    await tester.pump();
    expect(save.saved, hasLength(1));
    gate.complete();
    await tester.pumpAndSettle();
    expect(save.saved, hasLength(1));
    expect(find.byType(ScheduleScreen), findsNothing);
    expect(find.text('Schedule saved'), findsOneWidget);
  });

  testWidgets('a conflict with a reloaded schedule resets the editor', (
    tester,
  ) async {
    await pump(tester);
    final fresh = _schedule(
      quarters: [for (var i = 0; i < 672; i++) i % 3 == 0 ? 2 : 0],
    );
    save.onCall = () async {
      repo.channels = [_channel(fresh)];
      throw const Conflict('changed');
    };
    await edit(tester);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleScreen), findsOneWidget);
    expect(
      find.text(
        'The schedule was changed elsewhere. It has been reloaded; make your '
        'changes again.',
      ),
      findsOneWidget,
    );
    expect(saveEnabled(tester), isFalse);
    // The next save starts from the reloaded schedule.
    save.onCall = null;
    await brush(tester, 1);
    await tester.tapAt(cell(tester, 0, 1));
    await tester.pump();
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(save.saved.last.quarters[0], 2);
    expect(save.saved.last.quarters[1], 1);
    expect(save.saved.last.quarters[5], fresh.quarters[5]);
  });

  testWidgets('a conflict with the same schedule pops with a message', (
    tester,
  ) async {
    await pump(tester);
    save.onCall = () async => throw const Conflict('changed');
    await edit(tester);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleScreen), findsNothing);
    expect(
      find.text(
        'The schedule was changed elsewhere. Open it again to see the '
        'current one.',
      ),
      findsOneWidget,
    );
  });

  final failures = <String, (Object, String)>{
    'ActionRejected': (const ActionRejected('Not allowed'), 'Not allowed'),
    'NotReachable': (const NotReachable('x'), cannotReachBanner),
    'ServerError': (const ServerError('x'), serverErrorBanner),
    'InvalidSchedule': (
      const InvalidSchedule('quarters'),
      'This schedule cannot be saved.',
    ),
  };
  for (final MapEntry(key: name, value: (error, text)) in failures.entries) {
    testWidgets('$name shows a message and keeps the edits', (tester) async {
      await pump(tester);
      save.onCall = () async => throw error;
      await edit(tester);
      await tester.tap(saveButton);
      await tester.pumpAndSettle();
      expect(find.byType(ScheduleScreen), findsOneWidget);
      expect(find.text(text), findsOneWidget);
      expect(saveEnabled(tester), isTrue);
    });
  }

  testWidgets('Unauthorized signs out', (tester) async {
    await pump(tester);
    save.onCall = () async => throw const Unauthorized('expired');
    await edit(tester);
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(signedOut, ['expired']);
  });
}
