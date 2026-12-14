import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/lights/light_screen.dart';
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

Channel light({
  ChannelFunction function = ChannelFunction.dimmerCctAndRgb,
  bool? on = true,
  int? brightness = 60,
  int? whiteTemperature = 30,
  int? hue = 120,
  int? colorBrightness = 80,
  bool online = true,
  Set<ActionKind>? actions,
}) => Channel(
  id: 7,
  caption: 'Lamp',
  location: const Location(id: 1, caption: 'Home'),
  function: function,
  state: LightState(
    on: on,
    brightness: brightness,
    whiteTemperature: whiteTemperature,
    hue: hue,
    colorBrightness: colorBrightness,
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
        home: LightScreen(controller: controller, channelId: channel.id),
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

  final brightness = find.byKey(const Key('brightness-slider'));
  final white = find.byKey(const Key('white-temperature-slider'));
  final hue = find.byKey(const Key('hue-slider'));
  final colour = find.byKey(const Key('colour-brightness-slider'));
  final lightSwitch = find.byKey(const Key('light-switch'));

  Offset at(WidgetTester tester, Finder slider, double fraction) {
    final rect = tester.getRect(slider);
    // Track runs between the thumb overlay padding, about 24 px each side.
    return Offset(
      rect.left + 24 + (rect.width - 48) * fraction,
      rect.center.dy,
    );
  }

  // Tap = press and release at the value.
  Future<void> tapAt(
    WidgetTester tester,
    Finder slider,
    double fraction,
  ) async {
    await tester.tapAt(at(tester, slider, fraction));
    await tester.pump();
  }

  Slider sliderOf(WidgetTester tester, Finder f) => tester.widget<Slider>(f);

  screenTest('a dimmer shows only brightness', (tester) async {
    await pump(tester, light(function: ChannelFunction.dimmer));
    expect(brightness, findsOneWidget);
    expect(white, findsNothing);
    expect(hue, findsNothing);
    expect(colour, findsNothing);
    expect(find.text('Brightness'), findsOneWidget);
    expect(find.text('60 %'), findsOneWidget);
  });

  screenTest('a CCT dimmer adds white temperature with warm and cold', (
    tester,
  ) async {
    await pump(tester, light(function: ChannelFunction.dimmerCct));
    expect(brightness, findsOneWidget);
    expect(white, findsOneWidget);
    expect(hue, findsNothing);
    expect(find.text('White temperature'), findsOneWidget);
    expect(find.text('30 %'), findsOneWidget);
    expect(find.text('warm'), findsOneWidget);
    expect(find.text('cold'), findsOneWidget);
  });

  screenTest('RGB lighting shows only the colour sliders', (tester) async {
    await pump(tester, light(function: ChannelFunction.rgbLighting));
    expect(brightness, findsNothing);
    expect(white, findsNothing);
    expect(hue, findsOneWidget);
    expect(colour, findsOneWidget);
    expect(find.text('Colour'), findsOneWidget);
    expect(find.text('Colour brightness'), findsOneWidget);
    expect(find.text('120°'), findsOneWidget);
    expect(find.text('80 %'), findsOneWidget);
  });

  for (final (width, cap) in [
    (1600.0, 720.0),
    (840.0, 720.0),
    (839.0, 839.0),
  ]) {
    screenTest('content is $cap dp wide at $width dp', (tester) async {
      tester.view.physicalSize = Size(width, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester, light());
      final column = find
          .descendant(of: find.byType(WideCap), matching: find.byType(Column))
          .first;
      expect(tester.getSize(column).width, cap);
      expect(tester.getCenter(column).dx, width / 2);
    });
  }

  screenTest('dimmer, CCT and RGB shows all four at the reported values', (
    tester,
  ) async {
    await pump(tester, light());
    expect(sliderOf(tester, brightness).value, 60);
    expect(sliderOf(tester, white).value, 30);
    expect(sliderOf(tester, hue).value, 120);
    expect(sliderOf(tester, colour).value, 80);
    expect(sliderOf(tester, hue).max, 359);
    for (final t in ['60 %', '30 %', '120°', '80 %']) {
      expect(find.text(t), findsOneWidget);
    }
  });

  screenTest('a null value disables its slider and shows unknown', (
    tester,
  ) async {
    await pump(tester, light(brightness: null, whiteTemperature: null));
    expect(sliderOf(tester, brightness).onChanged, isNull);
    expect(sliderOf(tester, white).onChanged, isNull);
    expect(sliderOf(tester, hue).onChanged, isNotNull);
    expect(find.text('unknown'), findsNWidgets(2));
  });

  screenTest('colour sliders need both hue and colour brightness', (
    tester,
  ) async {
    await pump(tester, light(hue: null));
    expect(sliderOf(tester, hue).onChanged, isNull);
    expect(sliderOf(tester, colour).onChanged, isNull);
    expect(sliderOf(tester, brightness).onChanged, isNotNull);
  });

  screenTest('releasing brightness sends one SetLight with it only', (
    tester,
  ) async {
    await pump(tester, light());
    await tapAt(tester, brightness, 0.9);
    expect(repo.executed, hasLength(1));
    final sent = repo.executed.single.$2 as SetLight;
    expect(sent.brightness, 90);
    expect(sent.whiteTemperature, isNull);
    expect(sent.hue, isNull);
    expect(sent.colorBrightness, isNull);
    expect(find.text('pending'), findsOneWidget);
  });

  screenTest('releasing the white temperature sends it only', (tester) async {
    await pump(tester, light());
    await tapAt(tester, white, 0.7);
    final sent = repo.executed.single.$2 as SetLight;
    expect(sent.whiteTemperature, 70);
    expect(sent.brightness, isNull);
  });

  screenTest('releasing hue sends hue with the colour brightness', (
    tester,
  ) async {
    await pump(tester, light());
    await tapAt(tester, hue, 0.5);
    final sent = repo.executed.single.$2 as SetLight;
    expect(sent.hue, inInclusiveRange(179, 180));
    expect(sent.colorBrightness, 80);
    expect(sent.brightness, isNull);
  });

  screenTest('releasing colour brightness sends it with the hue', (
    tester,
  ) async {
    await pump(tester, light());
    await tapAt(tester, colour, 0.2);
    final sent = repo.executed.single.$2 as SetLight;
    expect(sent.colorBrightness, 20);
    expect(sent.hue, 120);
  });

  screenTest('dragging without release sends nothing', (tester) async {
    await pump(tester, light());
    final gesture = await tester.startGesture(at(tester, brightness, 0.6));
    await gesture.moveTo(at(tester, brightness, 0.9));
    await tester.pump();
    expect(find.text('90 %'), findsOneWidget);
    expect(repo.executed, isEmpty);
    await gesture.up();
    await tester.pump();
    expect(repo.executed, hasLength(1));
  });

  screenTest('releasing at the reported value sends nothing', (tester) async {
    await pump(tester, light());
    await tapAt(tester, brightness, 0.6);
    expect(repo.executed, isEmpty);
  });

  screenTest('the switch sends TurnOn and TurnOff', (tester) async {
    await pump(tester, light(on: false));
    await tester.tap(lightSwitch);
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repo.executed.single.$2, isA<TurnOn>());
    repo.channels = [light(on: true)];
    await controller.poll.refreshNow();
    await tester.pump();
    await tester.tap(lightSwitch);
    await tester.pump();
    expect(repo.executed.last.$2, isA<TurnOff>());
  });

  screenTest('the switch is absent without turnOn and turnOff', (tester) async {
    await pump(
      tester,
      light(actions: {ActionKind.turnOn, ActionKind.setLight}),
    );
    expect(lightSwitch, findsNothing);
  });

  screenTest('a new reported brightness resets only that slider', (
    tester,
  ) async {
    await pump(tester, light());
    await tapAt(tester, brightness, 0.9);
    await tapAt(tester, white, 0.7);
    repo.channels = [light(brightness: 50)];
    await controller.poll.refreshNow();
    await tester.pump();
    expect(sliderOf(tester, brightness).value, 50);
    expect(sliderOf(tester, white).value, 70);
  });

  screenTest('says not confirmed after 30 s without a match', (tester) async {
    await pump(tester, light());
    await tapAt(tester, brightness, 0.9);
    await tester.pump(PendingTracker.timeout);
    expect(find.text('Not confirmed by the device'), findsOneWidget);
  });

  screenTest('shows the action error', (tester) async {
    repo.executeFailure = const ActionRejected('Out of range');
    await pump(tester, light());
    await tapAt(tester, brightness, 0.9);
    expect(find.text('Out of range'), findsOneWidget);
  });

  screenTest('NotReachable shows the controller banner', (tester) async {
    await pump(tester, light());
    repo.statesFailure = const NotReachable('down');
    await controller.poll.refreshNow();
    await tester.pump();
    expect(find.byKey(const Key('error-banner')), findsOneWidget);
  });

  screenTest('offline disables the switch and every slider', (tester) async {
    await pump(tester, light(online: false));
    expect(find.text('offline'), findsOneWidget);
    expect(tester.widget<Switch>(lightSwitch).onChanged, isNull);
    for (final s in [brightness, white, hue, colour]) {
      expect(sliderOf(tester, s).onChanged, isNull);
    }
  });

  screenTest('without setLight every slider is disabled, the switch is not', (
    tester,
  ) async {
    await pump(tester, light(actions: {ActionKind.turnOn, ActionKind.turnOff}));
    for (final s in [brightness, white, hue, colour]) {
      expect(sliderOf(tester, s).onChanged, isNull);
    }
    expect(tester.widget<Switch>(lightSwitch).onChanged, isNotNull);
  });

  screenTest('sliders have semantics labels and value texts', (tester) async {
    final handle = tester.ensureSemantics();
    await pump(tester, light());
    for (final (slider, label, value) in [
      (brightness, 'Brightness', '60 %'),
      (white, 'White temperature', '30 %'),
      (hue, 'Colour', '120°'),
      (colour, 'Colour brightness', '80 %'),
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
