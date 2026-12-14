import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/covers/cover_screen.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/ui/layout.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';

import '../support/channel_actions.dart';

class FakeRepo implements ChannelRepository, UserIconRepository {
  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async => {};

  List<Channel> channels = [];
  Object? statesFailure;
  Object? executeFailure;
  final executed = <(int, ChannelAction)>[];

  @override
  Future<List<Channel>> listChannels() async => channels;

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  ) async {
    if (statesFailure != null) throw statesFailure!;
    return {for (final c in channels) c.id: (state: c.state, online: c.online)};
  }

  @override
  Future<void> rename(int channelId, String caption) async =>
      throw UnimplementedError();

  @override
  Future<void> saveSchedule(int channelId, WeeklySchedule schedule) async =>
      throw UnimplementedError();

  @override
  Future<void> execute(int channelId, ChannelAction action) async {
    if (executeFailure != null) throw executeFailure!;
    executed.add((channelId, action));
  }
}

Channel cover({
  ChannelFunction function = ChannelFunction.rollerShutter,
  int? shut = 30,
  int? tilt,
  bool notCalibrated = false,
  bool online = true,
  Set<ActionKind>? actions,
}) => Channel(
  id: 7,
  caption: 'Blind',
  location: const Location(id: 1, caption: 'Home'),
  function: function,
  state: ShutterState(
    shutPercent: shut,
    tiltPercent: tilt,
    notCalibrated: notCalibrated,
  ),
  online: online,
  actions: actions ?? actionsFor(function),
);

void main() {
  late FakeRepo repo;
  late PendingTracker tracker;
  late ChannelListController controller;

  Future<void> pump(WidgetTester tester, Channel channel) async {
    repo.channels = [channel];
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
    await controller.poll.refreshNow();
    controller.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(
        home: CoverScreen(controller: controller, channelId: channel.id),
      ),
    );
    await tester.pump();
  }

  setUp(() {
    repo = FakeRepo();
    tracker = PendingTracker();
  });

  void screenTest(
    String name,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(name, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
      controller.dispose();
      tracker.dispose();
    });
  }

  final position = find.byKey(const Key('position-slider'));
  final tilt = find.byKey(const Key('tilt-slider'));
  final set = find.byKey(const Key('cover-set'));

  // Drags a slider to [percent] of its width.
  Future<void> moveTo(WidgetTester tester, Finder slider, int percent) async {
    final rect = tester.getRect(slider);
    // Track runs between the thumb overlay padding, about 24 px each side.
    final width = rect.width - 48;
    await tester.tapAt(
      Offset(rect.left + 24 + width * percent / 100, rect.center.dy),
    );
    await tester.pump();
  }

  Slider sliderOf(WidgetTester tester, Finder f) => tester.widget<Slider>(f);

  for (final (width, cap) in [
    (1600.0, 720.0),
    (840.0, 720.0),
    (839.0, 839.0),
  ]) {
    screenTest('content is $cap dp wide at $width dp', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester, cover(shut: 40));
      final column = find
          .descendant(of: find.byType(WideCap), matching: find.byType(Column))
          .first;
      expect(tester.getSize(column).width, cap);
      expect(tester.getCenter(column).dx, width / 2);
    });
  }

  screenTest('position slider shows the reported value', (tester) async {
    await pump(tester, cover(shut: 40));
    expect(sliderOf(tester, position).value, 40);
    expect(find.text('40 %'), findsOneWidget);
    expect(tilt, findsNothing);
  });

  screenTest('tilt slider only for facade and vertical blinds', (tester) async {
    await pump(
      tester,
      cover(function: ChannelFunction.facadeBlind, shut: 40, tilt: 25),
    );
    expect(sliderOf(tester, tilt).value, 25);
    expect(find.text('25 %'), findsOneWidget);
  });

  screenTest('a null position or tilt disables that slider', (tester) async {
    await pump(
      tester,
      cover(function: ChannelFunction.verticalBlind, shut: null, tilt: null),
    );
    expect(sliderOf(tester, position).onChanged, isNull);
    expect(sliderOf(tester, tilt).onChanged, isNull);
    expect(find.text('unknown'), findsNWidgets(2));
  });

  screenTest('set is disabled while unchanged', (tester) async {
    await pump(tester, cover());
    expect(tester.widget<FilledButton>(set).onPressed, isNull);
  });

  screenTest('moving a slider back to the reported value disables set', (
    tester,
  ) async {
    await pump(tester, cover(shut: 30));
    await moveTo(tester, position, 80);
    expect(tester.widget<FilledButton>(set).onPressed, isNotNull);
    await moveTo(tester, position, 30);
    expect(tester.widget<FilledButton>(set).onPressed, isNull);
  });

  screenTest('without shutPartially the sliders and set are disabled', (
    tester,
  ) async {
    await pump(tester, cover(actions: {ActionKind.stop}));
    expect(tester.widget<FilledButton>(set).onPressed, isNull);
    expect(sliderOf(tester, position).onChanged, isNull);
  });

  screenTest('set is disabled while offline', (tester) async {
    await pump(tester, cover(online: false));
    expect(find.text('offline'), findsOneWidget);
    expect(tester.widget<FilledButton>(set).onPressed, isNull);
    expect(sliderOf(tester, position).onChanged, isNull);
  });

  screenTest('a cover that is not calibrated says so', (tester) async {
    await pump(tester, cover(shut: null, notCalibrated: true));
    expect(find.text('Not calibrated'), findsOneWidget);
    expect(tester.widget<FilledButton>(set).onPressed, isNull);
    expect(sliderOf(tester, position).onChanged, isNull);
  });

  screenTest('moving the position sends one ShutPartially without tilt', (
    tester,
  ) async {
    await pump(
      tester,
      cover(function: ChannelFunction.facadeBlind, shut: 30, tilt: 10),
    );
    await moveTo(tester, position, 40);
    expect(find.text('40 %'), findsOneWidget);
    await tester.tap(set);
    await tester.pump();
    final sent = repo.executed.single.$2 as ShutPartially;
    expect(sent.percent, 40);
    expect(sent.tilt, isNull);
    expect(tracker.statusOf(7), PendingStatus.pending);
    expect(find.text('pending'), findsOneWidget);
  });

  screenTest('moving only the tilt sends only the tilt', (tester) async {
    await pump(
      tester,
      cover(function: ChannelFunction.facadeBlind, shut: 30, tilt: 10),
    );
    await moveTo(tester, tilt, 60);
    await tester.tap(set);
    await tester.pump();
    final sent = repo.executed.single.$2 as ShutPartially;
    expect(sent.percent, isNull);
    expect(sent.tilt, 60);
  });

  screenTest('moving both sends one action with both', (tester) async {
    await pump(
      tester,
      cover(function: ChannelFunction.verticalBlind, shut: 30, tilt: 10),
    );
    await moveTo(tester, position, 80);
    await moveTo(tester, tilt, 60);
    await tester.tap(set);
    await tester.pump();
    final sent = repo.executed.single.$2 as ShutPartially;
    expect((sent.percent, sent.tilt), (80, 60));
  });

  screenTest('a new reported position resets only the position slider', (
    tester,
  ) async {
    await pump(
      tester,
      cover(function: ChannelFunction.facadeBlind, shut: 30, tilt: 10),
    );
    await moveTo(tester, position, 80);
    await moveTo(tester, tilt, 60);
    repo.channels = [
      cover(function: ChannelFunction.facadeBlind, shut: 50, tilt: 10),
    ];
    await controller.poll.refreshNow();
    await tester.pump();
    expect(sliderOf(tester, position).value, 50);
    expect(sliderOf(tester, tilt).value, 60);
  });

  screenTest('Reveal, Shut and Stop show only when offered', (tester) async {
    await pump(tester, cover(actions: {ActionKind.stop}));
    expect(find.text('Reveal'), findsNothing);
    expect(find.text('Shut'), findsNothing);
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(repo.executed.single.$2, isA<Stop>());
  });

  screenTest('a roller garage door says Open, Close, Stop and Set', (
    tester,
  ) async {
    await pump(tester, cover(function: ChannelFunction.rollerGarageDoor));
    for (final t in ['Open', 'Close', 'Stop']) {
      expect(find.widgetWithText(TextButton, t), findsOneWidget);
    }
    expect(find.text('Reveal'), findsNothing);
    expect(find.text('Shut'), findsNothing);
    expect(find.descendant(of: set, matching: find.text('Set')), findsOne);
  });

  screenTest('a roller shutter keeps Reveal, Shut, Stop', (tester) async {
    await pump(tester, cover());
    for (final t in ['Reveal', 'Shut', 'Stop']) {
      expect(find.widgetWithText(TextButton, t), findsOneWidget);
    }
  });

  screenTest('Set on a roller garage door sends only after confirming', (
    tester,
  ) async {
    await pump(tester, cover(function: ChannelFunction.rollerGarageDoor));
    await moveTo(tester, position, 40);
    await tester.tap(set);
    await tester.pumpAndSettle();
    expect(find.text('Set position Blind?'), findsOneWidget);
    expect(repo.executed, isEmpty);
    await tester.tap(find.widgetWithText(TextButton, 'Set position'));
    await tester.pumpAndSettle();
    expect((repo.executed.single.$2 as ShutPartially).percent, 40);
  });

  screenTest('Set on a roller shutter sends without a dialog', (tester) async {
    await pump(tester, cover());
    await moveTo(tester, position, 40);
    await tester.tap(set);
    await tester.pump();
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repo.executed.single.$2, isA<ShutPartially>());
  });

  screenTest('Reveal and Shut send their actions', (tester) async {
    await pump(tester, cover());
    await tester.tap(find.text('Reveal'));
    await tester.pump();
    await tester.tap(find.text('Shut'));
    await tester.pump();
    expect(repo.executed.map((e) => e.$2), [isA<Reveal>(), isA<Shut>()]);
  });

  screenTest('says not confirmed after 30 s without a match', (tester) async {
    await pump(tester, cover());
    await moveTo(tester, position, 80);
    await tester.tap(set);
    await tester.pump();
    await tester.pump(PendingTracker.timeout);
    expect(find.text('Not confirmed by the device'), findsOneWidget);
  });

  screenTest('shows the action error', (tester) async {
    repo.executeFailure = const ActionRejected('Out of range');
    await pump(tester, cover());
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('Out of range'), findsOneWidget);
  });

  screenTest('NotReachable shows the controller banner', (tester) async {
    await pump(tester, cover());
    repo.statesFailure = const NotReachable('down');
    await controller.poll.refreshNow();
    await tester.pump();
    expect(find.byKey(const Key('error-banner')), findsOneWidget);
  });

  screenTest('sliders have semantics labels and value texts', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(
      tester,
      cover(function: ChannelFunction.facadeBlind, shut: 40, tilt: 25),
    );
    for (final (slider, label, value) in [
      (position, 'Position', '40 %'),
      (tilt, 'Tilt', '25 %'),
    ]) {
      expect(
        tester.getSemantics(slider),
        matchesSemantics(
          label: label,
          value: value,
          hasIncreaseAction: true,
          hasDecreaseAction: true,
          hasFocusAction: true,
          isSlider: true,
          hasEnabledState: true,
          isEnabled: true,
          isFocusable: true,
        ),
      );
    }
    handle.dispose();
  });
}
