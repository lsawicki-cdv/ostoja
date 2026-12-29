import 'package:alchemist/alchemist.dart';

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/access_id.dart';
import 'package:ostoja_mobile/domain/entities/account_details.dart';
import 'package:ostoja_mobile/domain/entities/device.dart';
import 'package:ostoja_mobile/domain/entities/linked_item.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_detail_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_views.dart';
import 'package:ostoja_mobile/entry/flutter/about/about_screen.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/channels/channel_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/groups/group_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/groups/group_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/covers/cover_screen.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_controller.dart';
import 'package:ostoja_mobile/entry/flutter/home/home_screen.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_screen.dart';
import 'package:ostoja_mobile/entry/flutter/lights/light_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/management_lock.dart';
import 'package:ostoja_mobile/entry/flutter/management/unlock_dialog.dart';
import 'package:ostoja_mobile/entry/flutter/meters/meter_screen.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/entry/flutter/scenes/scene_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/scenes/scene_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/ui/scene_card.dart';
import 'package:ostoja_mobile/entry/flutter/settings/settings_screen.dart';
import 'package:ostoja_mobile/entry/flutter/settings/theme_controller.dart';
import 'package:ostoja_mobile/entry/flutter/sign_in/sign_in_controller.dart';
import 'package:ostoja_mobile/use_cases/load_theme.dart';
import 'package:ostoja_mobile/use_cases/save_theme.dart';
import 'package:ostoja_mobile/entry/flutter/sign_in/sign_in_screen.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/schedule_screen.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/set_hours_dialog.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/thermostat_screen.dart';
import 'package:ostoja_mobile/entry/flutter/ui/channel_card.dart';
import 'package:ostoja_mobile/entry/flutter/ui/confirm_action.dart';
import 'package:ostoja_mobile/entry/flutter/ui/group_card.dart';
import 'package:ostoja_mobile/entry/flutter/ui/rename_dialog.dart';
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
import 'package:ostoja_mobile/entry/flutter/ui/cloud_schedule_card.dart';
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

/// In-memory data only, with made-up captions (ADR-0011).
class _Repo implements ChannelRepository, UserIconRepository {
  _Repo(this.channels);

  final List<Channel> channels;

  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async => {
    _iconId: UserIcon(id: _iconId, images: [_png]),
  };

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

const _width = 360.0;
const _iconId = 7;

// A 1x1 PNG: the card shows the user-icon backdrop, which is what matters here.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);
const _range = (min: 10.0, max: 25.0);
final _now = DateTime(2026, 1, 8, 12);
final _nowSecs = _now.millisecondsSinceEpoch ~/ 1000;

Channel _ch(
  int id,
  String caption,
  ChannelFunction f,
  ChannelState state, {
  bool online = true,
  String room = 'Home',
  ({double min, double max})? range,
  int? userIconId,
  WeeklySchedule? schedule,
  double? heatCoolOffset,
}) => Channel(
  id: id,
  caption: caption,
  location: Location(id: 1, caption: room),
  function: f,
  state: state,
  online: online,
  actions: actionsFor(f),
  temperatureRange: range,
  userIconId: userIconId,
  schedule: schedule,
  heatCoolOffset: heatCoolOffset,
);

// Made up: program 1 (21 °C) 06:00-22:00 on every day, program 2 (17 °C) else.
final _schedule = WeeklySchedule(
  quarters: [
    for (var i = 0; i < 672; i++) (i % 96 >= 24 && i % 96 < 88) ? 1 : 2,
  ],
  programs: const {
    1: Program(mode: ThermostatMode.heat, heat: 21),
    2: Program(mode: ThermostatMode.heat, heat: 17),
  },
);

final _listChannels = [
  _ch(
    1,
    'Lamp',
    ChannelFunction.powerSwitch,
    const SwitchState(on: true),
    userIconId: _iconId,
  ),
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
      mode: ThermostatMode.heat,
      scheduleRunning: false,
      temperature: 19.5,
      targetTemperature: 21,
    ),
    range: _range,
  ),
  _ch(
    5,
    'Attic',
    ChannelFunction.thermostat,
    const ThermostatState(
      mode: ThermostatMode.heat,
      scheduleRunning: false,
      temperature: 5,
    ),
    online: false,
    range: _range,
  ),
  _ch(
    6,
    'Garden',
    ChannelFunction.humidityAndTemperature,
    const ClimateState(temperature: 31, humidity: 40, batteryLevel: 80),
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
  _ch(
    18,
    'Terrace blind',
    ChannelFunction.facadeBlind,
    const ShutterState(shutPercent: 60, tiltPercent: 30),
  ),
  _ch(
    19,
    'Sofa light',
    ChannelFunction.dimmerCctAndRgb,
    const LightState(
      on: true,
      brightness: 60,
      whiteTemperature: 40,
      hue: 200,
      colorBrightness: 80,
    ),
  ),
];

final _openClose = [
  _ch(1, 'Driveway gate', ChannelFunction.gate, const BinaryState(hi: false)),
  _ch(2, 'Gate without sensor', ChannelFunction.gate, const BinaryState()),
  _ch(
    3,
    'Front door lock',
    ChannelFunction.doorLock,
    const BinaryState(hi: true),
  ),
  _ch(
    4,
    'Garden tap',
    ChannelFunction.valve,
    const ValveState(
      closed: false,
      manuallyClosed: false,
      flooding: false,
      motorProblem: false,
    ),
  ),
  _ch(
    5,
    'Cellar valve',
    ChannelFunction.valve,
    const ValveState(
      closed: true,
      manuallyClosed: false,
      flooding: true,
      motorProblem: false,
    ),
  ),
  _ch(
    6,
    'Garage door',
    ChannelFunction.rollerGarageDoor,
    const ShutterState(shutPercent: 100),
  ),
];

final _covers = [
  _ch(
    1,
    'Terrace blind',
    ChannelFunction.facadeBlind,
    const ShutterState(shutPercent: 60, tiltPercent: 30),
  ),
  _ch(
    2,
    'Roof window',
    ChannelFunction.roofWindow,
    const ShutterState(shutPercent: 25),
  ),
];

final _lights = [
  _ch(
    1,
    'Desk lamp',
    ChannelFunction.dimmer,
    const LightState(on: true, brightness: 70),
  ),
  _ch(
    2,
    'Sofa light',
    ChannelFunction.dimmerCctAndRgb,
    const LightState(
      on: true,
      brightness: 60,
      whiteTemperature: 40,
      hue: 200,
      colorBrightness: 80,
    ),
  ),
];

final _thermostats = [
  _ch(
    1,
    'Bedroom',
    ChannelFunction.thermostat,
    const ThermostatState(
      mode: ThermostatMode.heat,
      scheduleRunning: false,
      temperature: 19.5,
      targetTemperature: 21,
    ),
    range: _range,
  ),
  _ch(
    2,
    'Study',
    ChannelFunction.thermostat,
    const ThermostatState(
      mode: ThermostatMode.heat,
      scheduleRunning: false,
      temperature: 18,
    ),
    range: _range,
  ),
  _ch(
    3,
    'Attic',
    ChannelFunction.thermostat,
    const ThermostatState(
      mode: ThermostatMode.heat,
      scheduleRunning: false,
      temperature: 5,
      targetTemperature: 16,
    ),
    online: false,
    range: _range,
  ),
  _ch(
    4,
    'Hall',
    ChannelFunction.thermostat,
    const ThermostatState(
      mode: ThermostatMode.heat,
      scheduleRunning: true,
      temperature: 19.5,
      targetTemperature: 21,
    ),
    range: _range,
    schedule: _schedule,
  ),
  _ch(
    5,
    'Loft',
    ChannelFunction.thermostatHeatCool,
    const ThermostatState(
      mode: ThermostatMode.heatCool,
      scheduleRunning: false,
      temperature: 22,
      targetTemperature: 20,
      targetCool: 24,
    ),
    range: _range,
    schedule: _schedule,
    heatCoolOffset: 2,
  ),
  _ch(
    6,
    'Kitchen',
    ChannelFunction.thermostat,
    const ThermostatState(
      mode: ThermostatMode.heat,
      scheduleRunning: false,
      temperature: 19.5,
      targetTemperature: 22,
      heating: true,
    ),
    range: _range,
  ),
  _ch(
    7,
    'Studio',
    ChannelFunction.thermostatHeatCool,
    const ThermostatState(
      mode: ThermostatMode.heatCool,
      scheduleRunning: false,
      temperature: 26,
      targetTemperature: 20,
      targetCool: 24,
      cooling: true,
    ),
    range: _range,
    heatCoolOffset: 2,
  ),
];

final _meters = [
  _ch(
    1,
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
  ),
  _ch(
    2,
    'Gas',
    ChannelFunction.icGasMeter,
    const ImpulseCounterState(calculatedValue: 12.5, unit: 'm³'),
  ),
];

final _historyChannels = [
  _ch(
    1,
    'Garden',
    ChannelFunction.humidityAndTemperature,
    const ClimateState(temperature: 20, humidity: 40),
  ),
  _ch(
    2,
    'Main meter',
    ChannelFunction.electricityMeter,
    const ElectricityMeterState(phases: []),
  ),
];

ChannelListController _newList(List<Channel> channels) {
  final repo = _Repo(channels);
  return ChannelListController(
    listChannels: ListChannels(repo),
    refreshStates: RefreshChannelStates(repo),
    loadUserIcons: LoadUserIcons(repo),
    executeAction: ExecuteChannelAction(repo),
    setTemperature: SetThermostatTemperature(repo),
    renameChannel: RenameChannel(repo),
    saveSchedule: SaveSchedule(repo),
    tracker: PendingTracker(),
    onUnauthorized: (_) {},
  );
}

HistoryController _newHistory(Channel channel, List<HistorySample> samples) {
  final store = FakeHistoryStore()..files[channel.id] = samples;
  return HistoryController(
    channelId: channel.id,
    function: channel.function,
    read: ReadStoredHistory(store, () => _now),
    sync: SyncChannelHistory(FakeMeasurementLogs(), store, () => _now),
    build: const BuildHistoryChart(),
    now: () => _now,
    onCovered: () {},
    onUnauthorized: (_) {},
  );
}

/// One screen of the given size in the light or dark Ostoja theme.
Widget _screen(
  Brightness brightness,
  double height,
  Widget home, {
  double width = _width,
}) => SizedBox(
  width: width,
  height: height,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ostojaTheme(brightness),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(size: Size(width, height)),
      child: child!,
    ),
    home: home,
  ),
);

/// Golden of screens over one loaded channel list, each in both themes.
void _screens(
  String name,
  List<Channel> channels,
  double height,
  Map<String, Widget Function(ChannelListController)> screens, {
  Future<void> Function(WidgetTester tester)? after,
}) {
  ChannelListController? list;
  goldenTest(
    name,
    fileName: name.replaceAll(' ', '_'),
    pumpBeforeTest: (tester) async {
      await list!.poll.refreshNow();
      list!.poll.onCovered();
      await tester.pump();
      await tester.pump();
      await after?.call(tester);
    },
    builder: () {
      final c = list = _newList(channels);
      addTearDown(c.dispose);
      return GoldenTestGroup(
        columns: 2,
        columnWidthBuilder: (_) => const FixedColumnWidth(_width),
        children: [
          for (final MapEntry(:key, :value) in screens.entries)
            for (final b in Brightness.values)
              GoldenTestScenario(
                name: '$key, ${b.name}',
                child: _screen(b, height, value(c)),
              ),
        ],
      );
    },
  );
}

Scene _scene(
  int id,
  String caption, {
  bool enabled = true,
  SceneState state = const SceneIdle(),
}) => Scene(
  id: id,
  caption: caption,
  location: const Location(id: 1, caption: 'Home'),
  enabled: enabled,
  actions: const {SceneActionKind.execute, SceneActionKind.interrupt},
  state: state,
);

final _scenes = [
  _scene(1, 'Evening'),
  _scene(2, 'Movie', state: const SceneRunning(left: Duration(seconds: 65))),
  _scene(3, 'Holiday', enabled: false),
  _scene(4, 'Night', enabled: false, state: const SceneRunning()),
];

// Fixed, so "today" and "tomorrow" in the images never move.
final _scheduleNow = DateTime(2026, 12, 14, 9);

CloudSchedule _cloudSchedule(
  int id,
  String caption, {
  bool enabled = true,
  DateTime? nextRun,
  bool failed = false,
  CloudScheduleMode mode = CloudScheduleMode.daily,
  ScheduleTarget target = const ScheduleTarget(
    kind: ScheduleTargetKind.channel,
    id: 1,
    caption: 'Hall lamp',
    function: ChannelFunction.powerSwitch,
  ),
}) => CloudSchedule(
  id: id,
  caption: caption,
  target: target,
  mode: mode,
  enabled: enabled,
  nextRun: nextRun,
  lastRunFailed: failed,
);

final _cloudSchedules = [
  _cloudSchedule(1, 'Morning', nextRun: DateTime(2026, 12, 14, 18, 30)),
  _cloudSchedule(2, 'Weekend', enabled: false, mode: CloudScheduleMode.once),
  _cloudSchedule(
    3,
    'Night',
    failed: true,
    nextRun: DateTime(2026, 12, 15, 7, 30),
    target: const ScheduleTarget(
      kind: ScheduleTargetKind.group,
      id: 2,
      caption: 'Lamps',
      function: ChannelFunction.powerSwitch,
    ),
  ),
  _cloudSchedule(
    4,
    'Evening show',
    mode: CloudScheduleMode.crontab,
    nextRun: DateTime(2026, 12, 18, 20),
    target: const ScheduleTarget(
      kind: ScheduleTargetKind.scene,
      id: 3,
      caption: 'Movie',
    ),
  ),
  _cloudSchedule(5, 'Garden', mode: CloudScheduleMode.minutely),
];

ChannelGroup _group(
  int id,
  String caption,
  List<bool?> on, {
  List<bool> online = const [],
}) => ChannelGroup(
  id: id,
  caption: caption,
  location: const Location(id: 1, caption: 'Home'),
  function: ChannelFunction.powerSwitch,
  actions: const {ActionKind.turnOn, ActionKind.turnOff},
  members: [
    for (var i = 0; i < on.length; i++)
      GroupMember(
        channelId: id * 10 + i,
        online: i >= online.length || online[i],
        state: SwitchState(on: on[i]),
      ),
  ],
);

final _groups = [
  _group(1, 'Lamps', [true, false, true]),
  _group(2, 'Garden', [true, true, true]),
  _group(3, 'Porch', [true, false], online: [false, false]),
];

/// A lock in a fixed state: a real unlock would leave its expiry timer behind.
class _FixedLock extends ManagementLock {
  _FixedLock({required this.unlocked})
    : super(
        account: CloudAccount(
          baseUrl: Uri.parse('https://svr1.supla.org'),
          token: 'unused',
        ),
        signInFactory: _fakeSignIn,
        onUnauthorized: (_) {},
      );

  final bool unlocked;

  @override
  WebappSession? get session => unlocked
      ? WebappSession(baseUrl: account.baseUrl, token: 'unused')
      : null;
}

/// One screen in both themes.
void _inThemes(String fileName, double height, Widget Function() screen) {
  goldenTest(
    fileName.replaceAll('_', ' '),
    fileName: fileName,
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final b in Brightness.values)
          GoldenTestScenario(name: b.name, child: _screen(b, height, screen())),
      ],
    ),
  );
}

final _devices = [
  Device(
    id: 1,
    enabled: true,
    comment: 'Boiler room',
    name: 'SONOFF-DS',
    connected: true,
    softwareVersion: '2.8.1',
    lastConnected: DateTime(2026, 1, 8, 11, 45),
    lastIp: '192.0.2.10',
    registered: DateTime(2025, 3, 2, 9, 30),
    registrationIp: '192.0.2.99',
    wifiSignal: 72,
    wifiRssi: -61,
    location: const LinkedItem(id: 2, caption: 'Basement'),
    channels: const [
      LinkedChannel(
        id: 3,
        function: ChannelFunction.powerSwitch,
        caption: 'Circulation pump',
      ),
      LinkedChannel(id: 4, function: ChannelFunction.thermometer),
    ],
  ),
  const Device(id: 5, enabled: true, name: 'ZAMEL-ROW-01', connected: false),
  const Device(id: 6, enabled: false, comment: 'Old switch in the garage'),
  const Device(id: 7, enabled: true),
];

final _accessId = AccessId(
  id: 8,
  enabled: true,
  caption: 'Family phones',
  activeNow: true,
  activeFrom: DateTime(2026, 1, 1),
  activeTo: DateTime(2026, 12, 31, 23, 59),
  activeHours: const {
    1: [8, 9, 10, 11, 14, 15],
    6: [10, 11, 12],
  },
  locations: const [LinkedItem(id: 2, caption: 'Basement')],
  clientApps: const [LinkedItem(id: 9, caption: 'Kitchen tablet')],
);

final _account = AccountDetails(
  email: 'user@example.test',
  timezone: 'Europe/Warsaw',
  locale: 'en_GB',
  devicesRegistrationUntil: DateTime(2026, 1, 9, 12),
);

void main() {
  _inThemes(
    'manage_devices',
    480,
    () => ManageListScreen<Device>(
      view: devicesView,
      load: () async => _devices,
      onUnauthorized: (_) {},
      onOpen: (_, _) {},
    ),
  );

  _inThemes(
    'manage_device',
    960,
    () => ManageDetailScreen<Device>(
      view: devicesView,
      load: () async => _devices,
      onUnauthorized: (_) {},
      id: 1,
      onOpenLink: (_) {},
    ),
  );

  _inThemes(
    'manage_access_id',
    720,
    () => ManageDetailScreen<AccessId>(
      view: accessIdsView,
      load: () async => [_accessId],
      onUnauthorized: (_) {},
      id: 8,
      onOpenLink: (_) {},
    ),
  );

  _inThemes(
    'manage_account',
    480,
    () => ManageDetailScreen<AccountDetails>(
      view: accountView,
      load: () async => [_account],
      onUnauthorized: (_) {},
      id: 0,
      onOpenLink: (_) {},
    ),
  );

  late ChannelListController wideChannels;
  // Thermostat cards that are heating and cooling now (icon and border).
  goldenTest(
    'thermostat card',
    fileName: 'thermostat_card',
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final channel in [_thermostats[5], _thermostats[6]])
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: '${channel.caption}, ${b.name}',
              child: _screen(
                b,
                200,
                Center(
                  child: SizedBox(
                    width: 170,
                    child: ChannelCard(
                      channel: channel,
                      onAction: (_) {},
                      onOpenThermostat: () {},
                      onOpenMeter: () {},
                    ),
                  ),
                ),
              ),
            ),
      ],
    ),
  );

  goldenTest(
    'signal card',
    fileName: 'signal_card',
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final (name, battery) in [('signal', null), ('with battery', 80)])
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: '$name, ${b.name}',
              child: _screen(
                b,
                200,
                Center(
                  child: SizedBox(
                    width: 170,
                    child: ChannelCard(
                      channel: _ch(
                        1,
                        'Lamp',
                        ChannelFunction.powerSwitch,
                        SwitchState(
                          on: true,
                          signalStrength: 72,
                          batteryLevel: battery,
                        ),
                      ),
                      onAction: (_) {},
                      onOpenThermostat: () {},
                      onOpenMeter: () {},
                    ),
                  ),
                ),
              ),
            ),
      ],
    ),
  );

  goldenTest(
    'scene card',
    fileName: 'scene_card',
    // No settle: the countdown ticker never stops by itself.
    pumpBeforeTest: (tester) async {
      await tester.pump();
      await tester.pump();
    },
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final (name, scene) in [
          ('idle', _scenes[0]),
          ('running', _scenes[1]),
          ('disabled', _scenes[2]),
        ])
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: '$name, ${b.name}',
              child: _screen(
                b,
                200,
                Center(
                  child: SizedBox(
                    width: 170,
                    child: SceneCard(scene: scene, onRun: () {}, onStop: () {}),
                  ),
                ),
              ),
            ),
      ],
    ),
  );

  SceneListController? sceneList;
  goldenTest(
    'scenes tab',
    fileName: 'scenes',
    pumpBeforeTest: (tester) async {
      await sceneList!.poll.refreshNow();
      sceneList!.poll.onCovered();
      await tester.pump();
      await tester.pump();
    },
    builder: () {
      final repo = FakeSceneRepository()..scenes = _scenes;
      final c = sceneList = SceneListController(
        listScenes: ListScenes(repo),
        runScene: RunScene(repo),
        interruptScene: InterruptScene(repo),
        loadUserIcons: LoadUserIcons(_Repo([])),
        onUnauthorized: (_) {},
      );
      addTearDown(c.dispose);
      return GoldenTestGroup(
        columns: 2,
        columnWidthBuilder: (_) => const FixedColumnWidth(_width),
        children: [
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: b.name,
              child: _screen(b, 520, SceneListScreen(controller: c)),
            ),
        ],
      );
    },
  );

  goldenTest(
    'schedule card',
    fileName: 'schedule_card',
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final (name, schedule, error) in [
          ('on with next run', _cloudSchedules[0], null),
          ('off', _cloudSchedules[1], null),
          ('last run failed', _cloudSchedules[2], null),
          (
            'action error',
            _cloudSchedules[1],
            'This schedule has no future run.',
          ),
        ])
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: '$name, ${b.name}',
              child: _screen(
                b,
                130,
                Center(
                  child: CloudScheduleCard(
                    schedule: schedule,
                    now: _scheduleNow,
                    busy: false,
                    actionError: error,
                    onChanged: (_) {},
                  ),
                ),
              ),
            ),
      ],
    ),
  );

  CloudScheduleListController? scheduleList;
  goldenTest(
    'schedules tab',
    fileName: 'schedules',
    pumpBeforeTest: (tester) async {
      await scheduleList!.poll.refreshNow();
      scheduleList!.poll.onCovered();
      await tester.pump();
      await tester.pump();
    },
    builder: () {
      final repo = FakeCloudScheduleRepository()..schedules = _cloudSchedules;
      final c = scheduleList = CloudScheduleListController(
        listCloudSchedules: ListCloudSchedules(repo),
        enableCloudSchedule: EnableCloudSchedule(repo),
        disableCloudSchedule: DisableCloudSchedule(repo),
        onUnauthorized: (_) {},
      );
      addTearDown(c.dispose);
      return GoldenTestGroup(
        columns: 2,
        columnWidthBuilder: (_) => const FixedColumnWidth(_width),
        children: [
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: b.name,
              child: _screen(
                b,
                640,
                CloudScheduleListScreen(controller: c, now: () => _scheduleNow),
              ),
            ),
        ],
      );
    },
  );

  goldenTest(
    'group card',
    fileName: 'group_card',
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final (name, group, pending) in [
          ('mixed', _groups[0], null),
          ('all on', _groups[1], null),
          ('all offline', _groups[2], null),
          ('pending', _groups[1], PendingStatus.pending),
        ])
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: '$name, ${b.name}',
              child: _screen(
                b,
                260,
                Center(
                  child: SizedBox(
                    width: 170,
                    child: GroupCard(
                      group: group,
                      pending: pending,
                      onAction: (_) {},
                    ),
                  ),
                ),
              ),
            ),
      ],
    ),
  );

  GroupListController? groupList;
  goldenTest(
    'groups tab',
    fileName: 'groups',
    pumpBeforeTest: (tester) async {
      await groupList!.poll.refreshNow();
      groupList!.poll.onCovered();
      await tester.pump();
      await tester.pump();
    },
    builder: () {
      final repo = FakeChannelGroupRepository()..groups = _groups;
      final tracker = PendingTracker();
      final c = groupList = GroupListController(
        listGroups: ListChannelGroups(repo),
        executeAction: ExecuteGroupAction(repo),
        loadUserIcons: LoadUserIcons(_Repo([])),
        tracker: tracker,
        onUnauthorized: (_) {},
      );
      addTearDown(() {
        c.dispose();
        tracker.dispose();
      });
      return GoldenTestGroup(
        columns: 2,
        columnWidthBuilder: (_) => const FixedColumnWidth(_width),
        children: [
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: b.name,
              child: _screen(b, 640, GroupListScreen(controller: c)),
            ),
        ],
      );
    },
  );

  // The whole home, one golden per selected tab and one while unlocked.
  for (final (tab, unlocked) in const [
    ('Channels', false),
    ('Groups', false),
    ('Scenes', false),
    ('Schedules', false),
    ('Channels', true),
  ]) {
    late ChannelListController channels;
    late GroupListController groups;
    late SceneListController scenes;
    late CloudScheduleListController schedules;
    goldenTest(
      unlocked ? 'home, unlocked' : 'home, $tab tab',
      fileName: unlocked ? 'home_unlocked' : 'home_${tab.toLowerCase()}',
      // No settle: a running scene's countdown ticker never stops by itself.
      pumpBeforeTest: (tester) async {
        final polls = [channels.poll, groups.poll, scenes.poll, schedules.poll];
        for (final p in polls) {
          await p.refreshNow();
          p.onCovered();
        }
        await tester.pump();
        for (var i = 0; i < 2; i++) {
          await tester.tap(
            find
                .descendant(
                  of: find.byType(NavigationBar),
                  matching: find.text(tab),
                )
                .at(i),
          );
          await tester.pump();
        }
        for (final p in polls) {
          p.onCovered();
        }
        // Lets the bar's selection animation end.
        await tester.pump(const Duration(seconds: 1));
      },
      builder: () {
        channels = _newList(_listChannels.take(5).toList());
        final tracker = PendingTracker();
        final groupRepo = FakeChannelGroupRepository()..groups = _groups;
        groups = GroupListController(
          listGroups: ListChannelGroups(groupRepo),
          executeAction: ExecuteGroupAction(groupRepo),
          loadUserIcons: LoadUserIcons(_Repo([])),
          tracker: tracker,
          onUnauthorized: (_) {},
        );
        final sceneRepo = FakeSceneRepository()..scenes = _scenes;
        scenes = SceneListController(
          listScenes: ListScenes(sceneRepo),
          runScene: RunScene(sceneRepo),
          interruptScene: InterruptScene(sceneRepo),
          loadUserIcons: LoadUserIcons(_Repo([])),
          onUnauthorized: (_) {},
        );
        final scheduleRepo = FakeCloudScheduleRepository()
          ..schedules = _cloudSchedules;
        schedules = CloudScheduleListController(
          listCloudSchedules: ListCloudSchedules(scheduleRepo),
          enableCloudSchedule: EnableCloudSchedule(scheduleRepo),
          disableCloudSchedule: DisableCloudSchedule(scheduleRepo),
          onUnauthorized: (_) {},
        );
        final management = _FixedLock(unlocked: unlocked);
        addTearDown(() {
          management.dispose();
          channels.dispose();
          groups.dispose();
          scenes.dispose();
          schedules.dispose();
          tracker.dispose();
        });
        return GoldenTestGroup(
          columns: 2,
          columnWidthBuilder: (_) => const FixedColumnWidth(_width),
          children: [
            for (final b in Brightness.values)
              GoldenTestScenario(
                name: b.name,
                child: _screen(
                  b,
                  640,
                  HomeScreen(
                    management: management,
                    channelsPoll: channels.poll,
                    groupsPoll: groups.poll,
                    scenesPoll: scenes.poll,
                    schedulesPoll: schedules.poll,
                    channels: ChannelListScreen(
                      controller: channels,
                      onOpenThermostat: (_) {},
                      onOpenMeter: (_) {},
                      onSignOut: () {},
                    ),
                    groups: GroupListScreen(
                      controller: groups,
                      onSignOut: () {},
                    ),
                    scenes: SceneListScreen(
                      controller: scenes,
                      onSignOut: () {},
                    ),
                    schedules: CloudScheduleListScreen(
                      controller: schedules,
                      now: () => _scheduleNow,
                      onSignOut: () {},
                    ),
                    manage: ManageScreen(onOpen: (_) {}, onSignOut: () {}),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  // A wide window: rail and channel grid.
  for (final unlocked in [false, true]) {
    goldenTest(
      unlocked ? 'home, unlocked, wide' : 'home, wide',
      fileName: unlocked ? 'home_unlocked_wide' : 'home_wide',
      pumpBeforeTest: (tester) async {
        await wideChannels.poll.refreshNow();
        wideChannels.poll.onCovered();
        await tester.pump();
        await tester.pump();
      },
      builder: () {
        final tracker = PendingTracker();
        final groupRepo = FakeChannelGroupRepository()..groups = _groups;
        final groups = GroupListController(
          listGroups: ListChannelGroups(groupRepo),
          executeAction: ExecuteGroupAction(groupRepo),
          loadUserIcons: LoadUserIcons(_Repo([])),
          tracker: tracker,
          onUnauthorized: (_) {},
        );
        final sceneRepo = FakeSceneRepository()..scenes = _scenes;
        final scenes = SceneListController(
          listScenes: ListScenes(sceneRepo),
          runScene: RunScene(sceneRepo),
          interruptScene: InterruptScene(sceneRepo),
          loadUserIcons: LoadUserIcons(_Repo([])),
          onUnauthorized: (_) {},
        );
        final scheduleRepo = FakeCloudScheduleRepository()
          ..schedules = _cloudSchedules;
        final schedules = CloudScheduleListController(
          listCloudSchedules: ListCloudSchedules(scheduleRepo),
          enableCloudSchedule: EnableCloudSchedule(scheduleRepo),
          disableCloudSchedule: DisableCloudSchedule(scheduleRepo),
          onUnauthorized: (_) {},
        );
        wideChannels = _newList(_listChannels.take(8).toList());
        final management = _FixedLock(unlocked: unlocked);
        addTearDown(() {
          management.dispose();
          wideChannels.dispose();
          groups.dispose();
          scenes.dispose();
          schedules.dispose();
          tracker.dispose();
        });
        return GoldenTestGroup(
          columns: 1,
          columnWidthBuilder: (_) => const FixedColumnWidth(1280),
          children: [
            for (final b in Brightness.values)
              GoldenTestScenario(
                name: b.name,
                child: _screen(
                  b,
                  800,
                  width: 1280,
                  HomeScreen(
                    management: management,
                    channelsPoll: wideChannels.poll,
                    groupsPoll: groups.poll,
                    scenesPoll: scenes.poll,
                    schedulesPoll: schedules.poll,
                    channels: ChannelListScreen(
                      controller: wideChannels,
                      onOpenThermostat: (_) {},
                      onOpenMeter: (_) {},
                      onSignOut: () {},
                    ),
                    groups: GroupListScreen(
                      controller: groups,
                      onSignOut: () {},
                    ),
                    scenes: SceneListScreen(
                      controller: scenes,
                      onSignOut: () {},
                    ),
                    schedules: CloudScheduleListScreen(
                      controller: schedules,
                      now: () => _scheduleNow,
                      onSignOut: () {},
                    ),
                    manage: ManageScreen(onOpen: (_) {}, onSignOut: () {}),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  _screens('list', _listChannels, 1950, {
    'channels': (c) => ChannelListScreen(
      controller: c,
      onOpenThermostat: (_) {},
      onOpenMeter: (_) {},
      onOpenHistory: (_) {},
      onOpenCover: (_) {},
      onOpenLight: (_) {},
    ),
  });

  ChannelListScreen openCloseList(ChannelListController c) => ChannelListScreen(
    controller: c,
    onOpenThermostat: (_) {},
    onOpenMeter: (_) {},
    onOpenHistory: (_) {},
    onOpenCover: (_) {},
    onOpenLight: (_) {},
  );

  _screens('open close', _openClose, 1300, {'channels': openCloseList});

  // The dialog widget itself, so alchemist's wrapper needs no showDialog route.
  goldenTest(
    'confirm dialog',
    fileName: 'confirm_dialog',
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final (name, verb, caption) in const [
          ('gate Open', 'Open', 'Driveway gate'),
          ('950 Set position', 'Set position', 'Roof window'),
        ])
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: '$name, ${b.name}',
              child: _screen(
                b,
                260,
                Center(
                  child: ConfirmActionDialog(verb: verb, caption: caption),
                ),
              ),
            ),
      ],
    ),
  );

  goldenTest(
    'rename dialog',
    fileName: 'rename_dialog',
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final b in Brightness.values)
          GoldenTestScenario(
            name: b.name,
            child: _screen(
              b,
              360,
              Center(
                child: RenameDialog(caption: 'Bedroom', onSave: (_) async {}),
              ),
            ),
          ),
      ],
    ),
  );

  _inThemes(
    'manage',
    560,
    () => ManageScreen(onOpen: (_) {}, onSignOut: () {}),
  );

  goldenTest(
    'settings',
    fileName: 'settings',
    builder: () {
      final store = FakeSettingsStore();
      final theme = ThemeController(
        loadTheme: LoadTheme(store),
        saveTheme: SaveTheme(store),
      );
      addTearDown(theme.dispose);
      return GoldenTestGroup(
        columns: 2,
        columnWidthBuilder: (_) => const FixedColumnWidth(_width),
        children: [
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: b.name,
              child: _screen(b, 320, SettingsScreen(controller: theme)),
            ),
        ],
      );
    },
  );

  goldenTest(
    'about',
    fileName: 'about',
    pumpBeforeTest: precacheImages,
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final b in Brightness.values)
          GoldenTestScenario(
            name: b.name,
            child: _screen(b, 480, const AboutScreen()),
          ),
      ],
    ),
  );

  goldenTest(
    'unlock dialog',
    fileName: 'unlock_dialog',
    builder: () {
      final lock = _FixedLock(unlocked: false);
      addTearDown(lock.dispose);
      return GoldenTestGroup(
        columns: 2,
        columnWidthBuilder: (_) => const FixedColumnWidth(_width),
        children: [
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: b.name,
              child: _screen(b, 460, Center(child: UnlockDialog(lock: lock))),
            ),
        ],
      );
    },
  );

  goldenTest(
    'set hours dialog',
    fileName: 'set_hours_dialog',
    builder: () => GoldenTestGroup(
      columns: 2,
      columnWidthBuilder: (_) => const FixedColumnWidth(_width),
      children: [
        for (final b in Brightness.values)
          GoldenTestScenario(
            name: b.name,
            child: _screen(
              b,
              480,
              const Center(
                child: SetHoursDialog(
                  days: {0, 1, 2, 3, 4},
                  programs: [1, 2],
                  program: 1,
                ),
              ),
            ),
          ),
      ],
    ),
  );

  _screens('cover', _covers, 560, {
    'with tilt': (c) => CoverScreen(controller: c, channelId: 1),
    'without tilt': (c) => CoverScreen(controller: c, channelId: 2),
  });

  _screens('light', _lights, 760, {
    'dimmer': (c) => LightScreen(controller: c, channelId: 1),
    'CCT and RGB': (c) => LightScreen(controller: c, channelId: 2),
  });

  _screens('thermostat', _thermostats, 900, {
    'target set': (c) => ThermostatScreen(controller: c, channelId: 1),
    'no target': (c) => ThermostatScreen(controller: c, channelId: 2),
    'offline': (c) => ThermostatScreen(controller: c, channelId: 3),
    'schedule mode': (c) => ThermostatScreen(controller: c, channelId: 4),
    'heat and cool': (c) => ThermostatScreen(controller: c, channelId: 5),
    'heating': (c) => ThermostatScreen(controller: c, channelId: 6),
  });

  _screens('schedule', _thermostats, 900, {
    // The editor copies its channel when it opens, so wait for the load.
    'schedule': (c) => ListenableBuilder(
      listenable: c,
      builder: (_, _) => c.channels == null
          ? const SizedBox()
          : ScheduleScreen(controller: c, channelId: 4),
    ),
  });

  // The program dialog is private to the editor: open it from the screen.
  _screens(
    'setpoint dialog',
    _thermostats,
    900,
    {
      'program 1': (c) => ListenableBuilder(
        listenable: c,
        builder: (_, _) => c.channels == null
            ? const SizedBox()
            : ScheduleScreen(controller: c, channelId: 4),
      ),
    },
    after: (tester) async {
      final rows = find.byKey(const Key('program-1'));
      for (var i = 0; i < rows.evaluate().length; i++) {
        // Called directly: the second scenario lies outside the test view.
        tester.widget<ListTile>(rows.at(i)).onTap!();
      }
      await tester.pumpAndSettle();
    },
  );

  _screens('meter', _meters, 640, {
    'electricity': (c) =>
        MeterScreen(controller: c, channelId: 1, onOpenHistory: () {}),
    'impulse counter': (c) =>
        MeterScreen(controller: c, channelId: 2, onOpenHistory: () {}),
  });

  late HistoryController line;
  late HistoryController bars;
  _screens('history', _historyChannels, 640, {
    'line': (c) {
      line = _newHistory(_historyChannels[0], [
        for (var i = 1; i <= 24; i++)
          HistorySample(
            at: _nowSecs - i * 3600,
            temperature: 14.0 + (i % 12),
            humidity: 40.0 + i,
          ),
      ]);
      addTearDown(line.dispose);
      return HistoryScreen(history: line, list: c, channelId: 1);
    },
    'bars': (c) {
      bars = _newHistory(_historyChannels[1], [
        for (var i = 24; i >= 1; i--)
          HistorySample(
            at: _nowSecs - i * 3600,
            total: 100.0 + (24 - i) * 0.4 + (i % 5) * 0.3,
          ),
      ]);
      addTearDown(bars.dispose);
      return HistoryScreen(history: bars, list: c, channelId: 2);
    },
  });

  goldenTest(
    'sign in, e-mail',
    fileName: 'sign_in_email',
    pumpBeforeTest: precacheImages,
    builder: () {
      final controller = SignInController(
        decodeCloudAccount: const DecodeCloudAccount(),
        saveAccessToken: _NoSave(),
        store: _Store(),
        passwordSignInFactory: _fakeSignIn,
        onSignedIn: (_) {},
      );
      addTearDown(controller.dispose);
      return GoldenTestGroup(
        columns: 2,
        columnWidthBuilder: (_) => const FixedColumnWidth(_width),
        children: [
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: b.name,
              child: _screen(b, 640, SignInScreen(controller: controller)),
            ),
        ],
      );
    },
  );

  goldenTest(
    'sign in',
    fileName: 'sign_in',
    pumpBeforeTest: precacheImages,
    builder: () {
      final controller = SignInController(
        decodeCloudAccount: const DecodeCloudAccount(),
        saveAccessToken: _NoSave(),
        store: _Store(),
        passwordSignInFactory: _fakeSignIn,
        onSignedIn: (_) {},
      );
      addTearDown(controller.dispose);
      controller.setMode(SignInMode.token);
      return GoldenTestGroup(
        columns: 2,
        columnWidthBuilder: (_) => const FixedColumnWidth(_width),
        children: [
          for (final b in Brightness.values)
            GoldenTestScenario(
              name: b.name,
              child: _screen(b, 640, SignInScreen(controller: controller)),
            ),
        ],
      );
    },
  );
}
