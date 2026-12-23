import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/about/about_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/management_lock.dart';
import 'package:ostoja_mobile/domain/entities/device.dart';
import 'package:ostoja_mobile/domain/entities/linked_item.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_detail_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_views.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/groups/group_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/groups/group_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_controller.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_screen.dart';
import 'package:ostoja_mobile/entry/flutter/home/home_screen.dart';
import 'package:ostoja_mobile/entry/flutter/meters/meter_screen.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/scenes/scene_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/scenes/scene_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/settings/settings_screen.dart';
import 'package:ostoja_mobile/entry/flutter/settings/theme_controller.dart';
import 'package:ostoja_mobile/use_cases/load_theme.dart';
import 'package:ostoja_mobile/use_cases/save_theme.dart';
import 'package:ostoja_mobile/entry/flutter/sign_in/sign_in_controller.dart';
import 'package:ostoja_mobile/entry/flutter/sign_in/sign_in_screen.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/schedule_screen.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/thermostat_screen.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';
import 'package:ostoja_mobile/use_cases/build_history_chart.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/execute_channel_action.dart';
import 'package:ostoja_mobile/use_cases/execute_group_action.dart';
import 'package:ostoja_mobile/use_cases/interrupt_scene.dart';
import 'package:ostoja_mobile/use_cases/list_channel_groups.dart';
import 'package:ostoja_mobile/use_cases/list_channels.dart';
import 'package:ostoja_mobile/use_cases/list_scenes.dart';
import 'package:ostoja_mobile/use_cases/run_scene.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';
import 'package:ostoja_mobile/use_cases/read_stored_history.dart';
import 'package:ostoja_mobile/use_cases/refresh_channel_states.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart';
import 'package:ostoja_mobile/use_cases/save_schedule.dart';
import 'package:ostoja_mobile/use_cases/set_thermostat_temperature.dart';
import 'package:ostoja_mobile/use_cases/sync_channel_history.dart';

import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/entry/flutter/cloud_schedules/cloud_schedule_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/cloud_schedules/cloud_schedule_list_screen.dart';
import 'package:ostoja_mobile/use_cases/disable_cloud_schedule.dart';
import 'package:ostoja_mobile/use_cases/enable_cloud_schedule.dart';
import 'package:ostoja_mobile/use_cases/list_cloud_schedules.dart';

import '../unit/use_cases/fake_cloud_schedule_repository.dart';
import '../unit/use_cases/fake_channel_group_repository.dart';
import '../unit/use_cases/fake_history.dart';
import '../unit/use_cases/fake_password_sign_in.dart';
import '../unit/use_cases/fake_scene_repository.dart';
import '../unit/use_cases/fake_settings_store.dart';
import '../support/channel_actions.dart';

class _Repo implements ChannelRepository, UserIconRepository {
  _Repo(this.channels);

  final List<Channel> channels;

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
  Future<void> rename(int channelId, String caption) async =>
      throw UnimplementedError();

  @override
  Future<void> saveSchedule(int channelId, WeeklySchedule schedule) async =>
      throw UnimplementedError();

  @override
  Future<void> execute(int channelId, ChannelAction action) async {}
}

class _Store implements AccessTokenStore {
  @override
  Future<CloudAccount?> load() async => null;
  @override
  Future<void> save(CloudAccount account) async {}
  @override
  Future<String> installId() async => 'a1b2c3d4';
  @override
  Future<void> clear() async {}
}

FakePasswordSignIn _fakeSignIn() => FakePasswordSignIn(
  session: WebappSession(baseUrl: Uri.parse('https://x.test'), token: 't'),
  token: 'unused',
);

class _NoSave implements SaveAccessToken {
  @override
  Future<void> call(account) async {}
}

const _home = Location(id: 1, caption: 'Home');

Channel _ch(
  int id,
  String caption,
  ChannelFunction f,
  ChannelState state, {
  bool online = true,
  ({double min, double max})? range,
  WeeklySchedule? schedule,
}) => Channel(
  id: id,
  caption: caption,
  location: _home,
  function: f,
  state: state,
  online: online,
  actions: actionsFor(f),
  temperatureRange: range,
  schedule: schedule,
);

const _range = (min: 10.0, max: 25.0);

final _listChannels = [
  _ch(1, 'Lamp', ChannelFunction.powerSwitch, const SwitchState(on: true)),
  _ch(
    2,
    'Pump room lamp',
    ChannelFunction.lightSwitch,
    const SwitchState(on: false),
    online: false,
  ),
  _ch(
    3,
    'Blinds',
    ChannelFunction.rollerShutter,
    const ShutterState(shutPercent: 40),
  ),
  _ch(
    4,
    'Bedroom',
    ChannelFunction.thermostat,
    const ThermostatState(
      temperature: 19.5,
      targetTemperature: 21,
      mode: ThermostatMode.heat,
      scheduleRunning: false,
    ),
    range: _range,
  ),
  _ch(
    5,
    'Attic',
    ChannelFunction.thermostat,
    const ThermostatState(temperature: 5),
    online: false,
    range: _range,
  ),
  _ch(
    6,
    'Garden',
    ChannelFunction.humidityAndTemperature,
    const ClimateState(
      temperature: 31,
      humidity: 40,
      batteryLevel: 80,
      signalStrength: 72,
    ),
  ),
  _ch(7, 'Cellar', ChannelFunction.humidity, const ClimateState(humidity: 70)),
  _ch(
    8,
    'Main meter',
    ChannelFunction.electricityMeter,
    const ElectricityMeterState(
      phases: [
        ElectricityMeterPhase(
          number: 1,
          powerActive: 150,
          totalForwardActiveEnergy: 3.75,
        ),
      ],
    ),
  ),
  _ch(
    9,
    'Gas',
    ChannelFunction.icGasMeter,
    const ImpulseCounterState(calculatedValue: 12.5, unit: 'm³'),
  ),
  _ch(
    10,
    'Front door',
    ChannelFunction.doorSensor,
    const BinaryState(hi: true),
  ),
  _ch(
    11,
    'Basement flood',
    ChannelFunction.floodSensor,
    const BinaryState(hi: true),
  ),
  _ch(
    12,
    'Offline flood',
    ChannelFunction.floodSensor,
    const BinaryState(hi: true),
    online: false,
  ),
  _ch(
    13,
    'Rain tank',
    ChannelFunction.waterTank,
    const TankState(fillLevel: 20, warning: true),
  ),
  _ch(
    14,
    'Offline tank',
    ChannelFunction.waterTank,
    const TankState(fillLevel: 20, warning: true),
    online: false,
  ),
  _ch(
    15,
    'Septic',
    ChannelFunction.septicTank,
    const TankState(fillLevel: 95, alarm: true),
  ),
  _ch(16, 'Wind', ChannelFunction.windSensor, const ScalarState(value: 4.5)),
  _ch(17, 'Pump', ChannelFunction.pumpSwitch, const SwitchState()),
];

final _meter = _ch(
  8,
  'Main meter',
  ChannelFunction.electricityMeter,
  const ElectricityMeterState(
    phases: [
      ElectricityMeterPhase(
        number: 1,
        voltage: 230.5,
        current: 1.25,
        powerActive: 288,
        totalForwardActiveEnergy: 10.5,
      ),
    ],
  ),
);

void main() {
  final themes = {
    'light': ostojaTheme(Brightness.light),
    'dark': ostojaTheme(Brightness.dark),
  };
  final now = DateTime.fromMillisecondsSinceEpoch(2000000 * 1000);
  final nowSecs = now.millisecondsSinceEpoch ~/ 1000;
  late PendingTracker tracker;
  ChannelListController? list;
  HistoryController? history;

  setUp(() => tracker = PendingTracker());

  ChannelListController newList(List<Channel> channels) {
    final repo = _Repo(channels);
    return ChannelListController(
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
  }

  Future<void> guidelines(WidgetTester tester) async {
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
  }

  // Phone-sized screen, as A3 assumes: two columns at 360 dp.
  void phone(WidgetTester tester) {
    tester.view.physicalSize = const Size(360, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  void screenTest(
    String name,
    Future<void> Function(WidgetTester tester, ThemeData theme) body,
  ) {
    for (final MapEntry(key: mode, value: theme) in themes.entries) {
      testWidgets('$name, $mode', (tester) async {
        final semantics = tester.ensureSemantics();
        phone(tester);
        await body(tester, theme);
        semantics.dispose();
        await tester.pumpWidget(const SizedBox());
        list?.dispose();
        list = null;
        history?.dispose();
        history = null;
        tracker.dispose();
      });
    }
  }

  Future<void> pumpControlled(
    WidgetTester tester,
    ThemeData theme,
    List<Channel> channels,
    Widget Function(ChannelListController) screen,
  ) async {
    list = newList(channels);
    await list!.poll.refreshNow();
    list!.poll.onCovered();
    await tester.pumpWidget(MaterialApp(theme: theme, home: screen(list!)));
    await tester.pump();
    await tester.pump();
  }

  screenTest('list with every card kind, offline and alarm cards', (
    tester,
    theme,
  ) async {
    list = newList(_listChannels);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: ChannelListScreen(
          controller: list!,
          onOpenThermostat: (_) {},
          onOpenMeter: (_) {},
          onOpenHistory: (_) {},
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await guidelines(tester);
  });

  screenTest('scenes tab with idle, running and disabled scenes', (
    tester,
    theme,
  ) async {
    Scene scene(int id, String caption, bool enabled, SceneState state) =>
        Scene(
          id: id,
          caption: caption,
          location: const Location(id: 1, caption: 'Home'),
          enabled: enabled,
          actions: const {SceneActionKind.execute, SceneActionKind.interrupt},
          state: state,
        );
    final repo = FakeSceneRepository()
      ..scenes = [
        scene(1, 'Evening', true, const SceneIdle()),
        scene(
          2,
          'Movie',
          true,
          const SceneRunning(left: Duration(seconds: 65)),
        ),
        scene(3, 'Holiday', false, const SceneIdle()),
        scene(4, 'Night', false, const SceneRunning()),
      ];
    final scenes = SceneListController(
      listScenes: ListScenes(repo),
      runScene: RunScene(repo),
      interruptScene: InterruptScene(repo),
      loadUserIcons: LoadUserIcons(_Repo([])),
      onUnauthorized: (_) {},
    );
    addTearDown(scenes.dispose);
    await scenes.poll.refreshNow();
    scenes.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: SceneListScreen(controller: scenes),
      ),
    );
    await tester.pump();
    await tester.pump();
    await guidelines(tester);
  });

  screenTest('schedules tab with on, off and failed schedules', (
    tester,
    theme,
  ) async {
    const target = ScheduleTarget(
      kind: ScheduleTargetKind.channel,
      id: 1,
      caption: 'Hall lamp',
      function: ChannelFunction.powerSwitch,
    );
    CloudSchedule schedule(int id, String caption, bool on, bool failed) =>
        CloudSchedule(
          id: id,
          caption: caption,
          target: target,
          mode: CloudScheduleMode.daily,
          enabled: on,
          nextRun: on ? DateTime(2026, 12, 14, 18, 30) : null,
          lastRunFailed: failed,
        );
    final repo = FakeCloudScheduleRepository()
      ..schedules = [
        schedule(1, 'Morning', true, false),
        schedule(2, 'Weekend', false, false),
        schedule(3, 'Night', true, true),
      ];
    final schedules = CloudScheduleListController(
      listCloudSchedules: ListCloudSchedules(repo),
      enableCloudSchedule: EnableCloudSchedule(repo),
      disableCloudSchedule: DisableCloudSchedule(repo),
      onUnauthorized: (_) {},
    );
    addTearDown(schedules.dispose);
    await schedules.poll.refreshNow();
    schedules.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: CloudScheduleListScreen(
          controller: schedules,
          now: () => DateTime(2026, 12, 14, 9),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await guidelines(tester);
  });

  screenTest('groups tab with mixed, valve and offline groups', (
    tester,
    theme,
  ) async {
    const home = Location(id: 1, caption: 'Home');
    GroupMember m(int id, bool online, ChannelState state) =>
        GroupMember(channelId: id, online: online, state: state);
    final repo = FakeChannelGroupRepository()
      ..groups = [
        ChannelGroup(
          id: 1,
          caption: 'Lamps',
          location: home,
          function: ChannelFunction.powerSwitch,
          actions: const {ActionKind.turnOn, ActionKind.turnOff},
          members: [
            m(1, true, const SwitchState(on: true)),
            m(2, true, const SwitchState(on: false)),
            m(3, true, const SwitchState(on: true)),
          ],
        ),
        ChannelGroup(
          id: 2,
          caption: 'Water',
          location: home,
          function: ChannelFunction.valve,
          actions: const {ActionKind.open, ActionKind.close},
          members: [
            m(
              4,
              true,
              const ValveState(
                closed: true,
                manuallyClosed: false,
                flooding: true,
              ),
            ),
          ],
        ),
        ChannelGroup(
          id: 3,
          caption: 'Blinds',
          location: home,
          function: ChannelFunction.rollerShutter,
          actions: const {ActionKind.reveal, ActionKind.shut, ActionKind.stop},
          members: [m(5, false, const ShutterState(shutPercent: 0))],
        ),
      ];
    final tracker = PendingTracker();
    final groups = GroupListController(
      listGroups: ListChannelGroups(repo),
      executeAction: ExecuteGroupAction(repo),
      loadUserIcons: LoadUserIcons(_Repo([])),
      tracker: tracker,
      onUnauthorized: (_) {},
    );
    addTearDown(() {
      groups.dispose();
      tracker.dispose();
    });
    await groups.poll.refreshNow();
    groups.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: GroupListScreen(controller: groups),
      ),
    );
    await tester.pump();
    await tester.pump();
    await guidelines(tester);
  });

  screenTest('home with the navigation bar over the groups tab', (
    tester,
    theme,
  ) async {
    list = newList(_listChannels);
    final sceneRepo = FakeSceneRepository();
    final scenes = SceneListController(
      listScenes: ListScenes(sceneRepo),
      runScene: RunScene(sceneRepo),
      interruptScene: InterruptScene(sceneRepo),
      loadUserIcons: LoadUserIcons(_Repo([])),
      onUnauthorized: (_) {},
    );
    final scheduleRepo = FakeCloudScheduleRepository();
    final schedules = CloudScheduleListController(
      listCloudSchedules: ListCloudSchedules(scheduleRepo),
      enableCloudSchedule: EnableCloudSchedule(scheduleRepo),
      disableCloudSchedule: DisableCloudSchedule(scheduleRepo),
      onUnauthorized: (_) {},
    );
    final groupRepo = FakeChannelGroupRepository();
    final groupTracker = PendingTracker();
    final groups = GroupListController(
      listGroups: ListChannelGroups(groupRepo),
      executeAction: ExecuteGroupAction(groupRepo),
      loadUserIcons: LoadUserIcons(_Repo([])),
      tracker: groupTracker,
      onUnauthorized: (_) {},
    );
    final cloud = Uri.parse('https://svr1.supla.org');
    final lock = ManagementLock(
      account: CloudAccount(baseUrl: cloud, token: 'pat'),
      signInFactory: () => FakePasswordSignIn(
        session: WebappSession(
          baseUrl: cloud,
          token: 'webapp',
          expiresIn: const Duration(minutes: 20),
        ),
        token: 'unused',
      ),
      onUnauthorized: (_) {},
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: HomeScreen(
          management: lock,
          channelsPoll: list!.poll,
          groupsPoll: groups.poll,
          scenesPoll: scenes.poll,
          schedulesPoll: schedules.poll,
          channels: ChannelListScreen(
            controller: list!,
            onOpenThermostat: (_) {},
            onOpenMeter: (_) {},
          ),
          groups: GroupListScreen(controller: groups),
          scenes: SceneListScreen(controller: scenes),
          schedules: CloudScheduleListScreen(controller: schedules),
          manage: const Text('manage tab'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    await guidelines(tester);
    await tester.tap(find.text('Groups'));
    await tester.pump();
    await tester.pump();
    await guidelines(tester);
    await lock.unlock('a@example.test', 'pw');
    await tester.pump();
    expect(find.text('Management unlocked'), findsOneWidget);
    await guidelines(tester);
    // The screen test disposes the list; these polls must stop first.
    await tester.pumpWidget(const SizedBox());
    scenes.dispose();
    schedules.dispose();
    groups.dispose();
    groupTracker.dispose();
    lock.dispose();
  });

  screenTest('manage tab', (tester, theme) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: ManageScreen(onOpen: (_) {}, onSignOut: () {}),
      ),
    );
    await guidelines(tester);
  });

  screenTest('schedule screen', (tester, theme) async {
    final channel = _ch(
      4,
      'Bedroom',
      ChannelFunction.thermostat,
      const ThermostatState(
        temperature: 19.5,
        targetTemperature: 21,
        mode: ThermostatMode.heat,
        scheduleRunning: false,
      ),
      range: _range,
      schedule: WeeklySchedule(
        quarters: [
          for (var i = 0; i < 672; i++) (i % 96 >= 24 && i % 96 < 88) ? 1 : 2,
        ],
        programs: const {
          1: Program(mode: ThermostatMode.heat, heat: 21),
          2: Program(mode: ThermostatMode.heat, heat: 17),
        },
      ),
    );
    await pumpControlled(tester, theme, [
      channel,
    ], (c) => ScheduleScreen(controller: c, channelId: 4));
    await guidelines(tester);
  });

  screenTest('thermostat screen', (tester, theme) async {
    final channel = _ch(
      4,
      'Bedroom',
      ChannelFunction.thermostat,
      const ThermostatState(
        temperature: 19.5,
        targetTemperature: 21,
        mode: ThermostatMode.heat,
        scheduleRunning: false,
      ),
      range: _range,
    );
    await pumpControlled(tester, theme, [
      channel,
    ], (c) => ThermostatScreen(controller: c, channelId: 4));
    await guidelines(tester);
  });

  screenTest('meter screen', (tester, theme) async {
    final channel = _meter;
    await pumpControlled(tester, theme, [
      channel,
    ], (c) => MeterScreen(controller: c, channelId: 8, onOpenHistory: () {}));
    await guidelines(tester);
  });

  screenTest('history screen', (tester, theme) async {
    final channel = _ch(
      7,
      'Garden',
      ChannelFunction.humidityAndTemperature,
      const ClimateState(temperature: 20, humidity: 40),
    );
    final store = FakeHistoryStore();
    final logs = FakeMeasurementLogs();
    store.files[7] = [
      for (var i = 1; i <= 10; i++)
        HistorySample(
          at: nowSecs - i * 3600,
          temperature: 15.0 + i,
          humidity: 40.0 + i,
        ),
    ];
    history = HistoryController(
      channelId: 7,
      function: channel.function,
      read: ReadStoredHistory(store, () => now),
      sync: SyncChannelHistory(logs, store, () => now),
      build: const BuildHistoryChart(),
      now: () => now,
      onCovered: () {},
      onUnauthorized: (_) {},
    );
    await pumpControlled(tester, theme, [
      channel,
    ], (c) => HistoryScreen(history: history!, list: c, channelId: 7));
    await guidelines(tester);
  });

  Future<void> pumpSignIn(
    WidgetTester tester,
    ThemeData theme, {
    required bool error,
    SignInMode mode = SignInMode.token,
  }) async {
    final controller = SignInController(
      decodeCloudAccount: const DecodeCloudAccount(),
      saveAccessToken: _NoSave(),
      store: _Store(),
      passwordSignInFactory: _fakeSignIn,
      onSignedIn: (_) {},
    );
    addTearDown(controller.dispose);
    controller.setMode(mode);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: SignInScreen(controller: controller),
      ),
    );
    if (error) {
      await tester.tap(find.text('Continue'));
      await tester.pump();
      expect(find.text('Paste your access token first.'), findsOneWidget);
    }
  }

  screenTest('sign-in screen, e-mail mode', (tester, theme) async {
    await pumpSignIn(tester, theme, error: false, mode: SignInMode.email);
    await guidelines(tester);
  });

  screenTest('sign-in screen, token mode', (tester, theme) async {
    await pumpSignIn(tester, theme, error: false);
    await guidelines(tester);
  });

  screenTest('sign-in screen with an inline error', (tester, theme) async {
    await pumpSignIn(tester, theme, error: true);
    await guidelines(tester);
  });

  screenTest('settings', (tester, theme) async {
    final store = FakeSettingsStore()..error = StateError('no storage');
    final controller = ThemeController(
      loadTheme: LoadTheme(store),
      saveTheme: SaveTheme(store),
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: SettingsScreen(controller: controller),
      ),
    );
    await guidelines(tester);
    // With the failed-save banner.
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(find.text('Could not save this setting.'), findsOneWidget);
    await guidelines(tester);
  });

  screenTest('about', (tester, theme) async {
    await tester.pumpWidget(
      MaterialApp(theme: theme, home: const AboutScreen()),
    );
    await guidelines(tester);
  });

  const device = Device(
    id: 1,
    enabled: true,
    comment: 'Boiler room',
    connected: true,
    location: LinkedItem(id: 2, caption: 'Basement'),
    channels: [
      LinkedChannel(
        id: 3,
        function: ChannelFunction.powerSwitch,
        caption: 'Pump',
      ),
    ],
  );

  screenTest('management list', (tester, theme) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: ManageListScreen<Device>(
          view: devicesView,
          load: () async => [device],
          onUnauthorized: (_) {},
          onOpen: (_, _) {},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Boiler room'), findsOneWidget);
    await guidelines(tester);
  });

  screenTest('management detail', (tester, theme) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: ManageDetailScreen<Device>(
          view: devicesView,
          load: () async => [device],
          onUnauthorized: (_) {},
          id: 1,
          onOpenLink: (_) {},
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Basement'), findsOneWidget);
    await guidelines(tester);
  });
}
