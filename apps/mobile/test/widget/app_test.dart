import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/scene.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';
import 'package:ostoja_mobile/domain/entities/live_event.dart';
import 'package:ostoja_mobile/domain/entities/live_identity.dart';
import 'package:ostoja_mobile/domain/entities/theme_choice.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/repositories/user_icon_repository.dart';
import 'package:ostoja_mobile/domain/entities/history.dart';
import 'package:ostoja_mobile/domain/repositories/measurement_log_repository.dart';
import 'package:ostoja_mobile/domain/repositories/cloud_account_verifier.dart';
import 'package:ostoja_mobile/entry/adapters/web/no_live_identity_store.dart';
import 'package:ostoja_mobile/entry/config/app.dart';
import 'package:ostoja_mobile/entry/flutter/home/home_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/management_lock.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_detail_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_screen.dart';
import 'package:ostoja_mobile/entry/flutter/about/about_screen.dart';
import 'package:ostoja_mobile/entry/flutter/settings/settings_screen.dart';
import 'package:ostoja_mobile/domain/entities/access_id.dart';
import 'package:ostoja_mobile/domain/entities/account_details.dart';
import 'package:ostoja_mobile/domain/entities/client_app.dart';
import 'package:ostoja_mobile/domain/entities/cloud_notification.dart';
import 'package:ostoja_mobile/domain/entities/device.dart';
import 'package:ostoja_mobile/domain/entities/linked_item.dart';
import 'package:ostoja_mobile/domain/entities/managed_location.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart'
    show requiredScopes;
import 'package:ostoja_mobile/entry/flutter/covers/cover_screen.dart';
import 'package:ostoja_mobile/entry/flutter/history/history_screen.dart';
import 'package:ostoja_mobile/entry/flutter/lights/light_screen.dart';

import '../unit/use_cases/fake_channel_group_repository.dart';
import '../unit/use_cases/fake_cloud_schedule_repository.dart';
import '../unit/use_cases/fake_history.dart';
import '../unit/use_cases/fake_live.dart';
import '../unit/use_cases/fake_management_repository.dart';
import '../unit/use_cases/fake_password_sign_in.dart';
import '../unit/use_cases/fake_scene_repository.dart';
import '../unit/use_cases/fake_settings_store.dart';
import '../support/channel_actions.dart';

class MemoryStore implements AccessTokenStore {
  CloudAccount? account;
  bool loadFails = false;
  bool clearFails = false;
  int clears = 0;

  @override
  Future<CloudAccount?> load() async {
    if (loadFails) throw const FormatException('secret-token-text');
    return account;
  }

  @override
  Future<void> save(CloudAccount a) async => account = a;

  @override
  Future<String> installId() async => 'a1b2c3d4';
  @override
  Future<void> clear() async {
    clears++;
    if (clearFails) throw StateError('secret-token-text');
    account = null;
  }
}

class _CountingScenes extends FakeSceneRepository {
  int lists = 0;

  @override
  Future<List<Scene>> listScenes() {
    lists++;
    return super.listScenes();
  }
}

class _CountingSchedules extends FakeCloudScheduleRepository {
  int lists = 0;

  @override
  Future<List<CloudSchedule>> listSchedules() {
    lists++;
    return super.listSchedules();
  }
}

class _CountingGroups extends FakeChannelGroupRepository {
  int lists = 0;

  @override
  Future<List<ChannelGroup>> listGroups() {
    lists++;
    return super.listGroups();
  }
}

/// Holds the theme read until [gate] completes.
class _GatedThemeStore extends FakeSettingsStore {
  final gate = Completer<void>();

  @override
  Future<ThemeChoice?> loadTheme() async {
    await gate.future;
    return super.loadTheme();
  }
}

/// A sign-in client whose `revoke` never answers.
class _HangingRevoke extends FakePasswordSignIn {
  _HangingRevoke(FakePasswordSignIn like)
    : super(session: like.session, token: like.token);

  final asked = <String>[];

  @override
  Future<void> revoke(WebappSession session) {
    asked.add(session.token);
    return Completer<void>().future;
  }
}

class FakeClient
    implements
        ChannelRepository,
        CloudAccountVerifier,
        UserIconRepository,
        MeasurementLogRepository {
  @override
  Future<List<HistorySample>> measurementLogs(
    int channelId,
    ChannelFunction function, {
    required int afterTimestamp,
  }) async => [];

  @override
  Future<Map<int, UserIcon>> userIcons(Set<int> ids) async => {};

  Object? listFailure;

  /// Channel loads plus state refreshes: one per poll round.
  int lists = 0;
  Object? verifyFailure;
  int verifies = 0;
  Set<String> scopes = {...requiredScopes};

  /// Holds the next `verify` until completed with the scopes to return.
  Completer<Set<String>>? verifyGate;

  @override
  Future<Set<String>> verify(CloudAccount account) async {
    verifies++;
    final gate = verifyGate;
    verifyGate = null;
    if (gate != null) return gate.future;
    if (verifyFailure != null) throw verifyFailure!;
    return scopes;
  }

  @override
  Future<List<Channel>> listChannels() async {
    lists++;
    if (listFailure != null) throw listFailure!;
    return [
      Channel(
        id: 2,
        caption: 'Garden thermometer',
        location: const Location(id: 1, caption: 'Home'),
        function: ChannelFunction.thermometer,
        state: const ClimateState(temperature: 20),
        online: true,
        actions: actionsFor(ChannelFunction.thermometer),
      ),
      Channel(
        id: 1,
        caption: 'Lamp',
        location: const Location(id: 1, caption: 'Home'),
        function: ChannelFunction.lightSwitch,
        state: const SwitchState(on: false),
        online: true,
        actions: actionsFor(ChannelFunction.lightSwitch),
      ),
      Channel(
        id: 3,
        caption: 'Terrace blind',
        location: const Location(id: 1, caption: 'Home'),
        function: ChannelFunction.rollerShutter,
        state: const ShutterState(shutPercent: 40),
        online: true,
        actions: actionsFor(ChannelFunction.rollerShutter),
      ),
      Channel(
        id: 4,
        caption: 'Hall dimmer',
        location: const Location(id: 1, caption: 'Home'),
        function: ChannelFunction.dimmer,
        state: const LightState(on: true, brightness: 60),
        online: true,
        actions: actionsFor(ChannelFunction.dimmer),
      ),
    ];
  }

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  ) async {
    lists++;
    return {1: (state: const SwitchState(on: false), online: true)};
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

final cloud = base64.encode(utf8.encode('https://cloud.example.test'));
final account = CloudAccount(
  baseUrl: Uri.parse('https://cloud.example.test'),
  token: 'FAKE-TOKEN-NOT-REAL.$cloud',
);

void main() {
  late MemoryStore store;
  late FakeClient client;
  late _CountingScenes scenes;
  late _CountingGroups groups;
  late _CountingSchedules schedules;
  late List<CloudAccount> created;
  late List<CloudAccount> closed;
  late List<FakeHistoryStore> histories;
  late FakeLiveIdentityStore liveStore;
  late FakeLiveChannelSource liveSource;
  late FakeSettingsStore settings;
  late FakeManagementRepository management;

  setUp(() {
    store = MemoryStore();
    client = FakeClient();
    scenes = _CountingScenes();
    groups = _CountingGroups();
    schedules = _CountingSchedules();
    created = [];
    closed = [];
    histories = [];
    liveStore = FakeLiveIdentityStore();
    liveSource = FakeLiveChannelSource();
    settings = FakeSettingsStore();
    management = FakeManagementRepository();
  });

  Future<void> pump(
    WidgetTester tester, {
    bool live = true,
    PasswordSignIn Function()? signInFactory,
  }) async {
    await tester.pumpWidget(
      OstojaApp(
        store: store,
        settingsStore: settings,
        liveIdentityStore: liveStore,
        liveRegistrationFactory: live ? FakeLiveRegistration.new : null,
        liveSourceFactory: live ? () => liveSource : null,
        historyStoreFactory: () {
          final h = FakeHistoryStore();
          histories.add(h);
          return h;
        },
        passwordSignInFactory:
            signInFactory ??
            () => FakePasswordSignIn(
              session: WebappSession(
                baseUrl: Uri.parse('https://x.test'),
                token: 't',
              ),
              token: 'unused',
            ),
        clientFactory: (a) {
          created.add(a);
          return (
            repository: client,
            verifier: client,
            icons: client,
            logs: client,
            scenes: scenes,
            groups: groups,
            cloudSchedules: schedules,
            management: management,
            close: () => closed.add(a),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
  }

  // Disposes before the test ends: pending poll timers fail the test otherwise.
  void appTest(String name, Future<void> Function(WidgetTester t) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
    });
  }

  Brightness shownBrightness(WidgetTester tester, Finder on) =>
      Theme.of(tester.element(on)).brightness;

  final emailField = find.widgetWithText(TextField, 'E-mail');

  Future<void> signIn(WidgetTester tester, [CloudAccount? who]) async {
    final toToken = find.text('Sign in with an access token instead');
    if (toToken.evaluate().isNotEmpty) {
      await tester.ensureVisible(toToken);
      await tester.tap(toToken);
      await tester.pump();
    }
    await tester.enterText(
      find.widgetWithText(TextField, 'Access token'),
      (who ?? account).token,
    );
    await tester.pump();
    await tester.ensureVisible(find.text('Continue'));
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Confirm and sign in'));
    await tester.tap(find.text('Confirm and sign in'));
    await tester.pumpAndSettle();
  }

  appTest(
    'without live factories sign-in works, polls and loads no live identity',
    (tester) async {
      final cloudUrl = base64.encode(utf8.encode('https://cloud.supla.org'));
      final suplaAccount = CloudAccount(
        baseUrl: Uri.parse('https://cloud.supla.org'),
        token: 'FAKE-TOKEN-NOT-REAL.$cloudUrl',
      );
      final fake = FakePasswordSignIn(
        session: WebappSession(baseUrl: suplaAccount.baseUrl, token: 't'),
        token: suplaAccount.token,
      );
      await pump(tester, live: false, signInFactory: () => fake);
      await tester.enterText(find.widgetWithText(TextField, 'E-mail'), 'a@b.c');
      await tester.enterText(find.widgetWithText(TextField, 'Password'), 'pw');
      await tester.pump();
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsOneWidget);
      final before = client.lists;
      await tester.pump(const Duration(seconds: 10));
      expect(client.lists, greaterThan(before));
      // A LiveController would load the identity when the list loads.
      expect(liveStore.loads, 0);
      expect(store.account, isNotNull);
      expect(fake.calls, contains('createPersonalToken'));
      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      expect(store.account, isNull);
      expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
    },
  );

  test('one live factory without the other fails an assertion', () {
    OstojaApp build({bool registration = false, bool source = false}) =>
        OstojaApp(
          store: MemoryStore(),
          settingsStore: FakeSettingsStore(),
          liveIdentityStore: NoLiveIdentityStore(),
          liveRegistrationFactory: registration
              ? FakeLiveRegistration.new
              : null,
          liveSourceFactory: source ? FakeLiveChannelSource.new : null,
          historyStoreFactory: FakeHistoryStore.new,
          passwordSignInFactory: () => throw UnimplementedError(),
          clientFactory: (_) => throw UnimplementedError(),
        );
    expect(() => build(registration: true), throwsAssertionError);
    expect(() => build(source: true), throwsAssertionError);
    expect(build, returnsNormally);
  });

  test(
    'restClientFactoryWith sends requests through the given client',
    () async {
      final seen = <Uri>[];
      final mock = MockClient((request) async {
        seen.add(request.url);
        return http.Response('{"scope":"channels_r"}', 200);
      });
      final built = restClientFactoryWith(() => mock)(account);
      expect(await built.verifier.verify(account), {'channels_r'});
      expect(seen.single.path, endsWith('/token-info'));
      built.close();
    },
  );

  appTest('a stored dark choice darkens the sign-in screen', (tester) async {
    settings.theme = ThemeChoice.dark;
    await pump(tester);
    expect(shownBrightness(tester, emailField), Brightness.dark);
  });

  appTest('a stored dark choice darkens the home screen', (tester) async {
    store.account = account;
    settings.theme = ThemeChoice.dark;
    await pump(tester);
    expect(shownBrightness(tester, find.byType(HomeScreen)), Brightness.dark);
  });

  for (final signedIn in [false, true]) {
    final screen = signedIn ? 'home' : 'sign-in';
    appTest('the $screen screen waits for the stored theme', (tester) async {
      final gated = _GatedThemeStore()..theme = ThemeChoice.dark;
      settings = gated;
      if (signedIn) store.account = account;
      final first = signedIn ? find.byType(HomeScreen) : emailField;
      await pump(tester);
      expect(emailField, findsNothing);
      expect(find.byType(HomeScreen), findsNothing);
      gated.gate.complete();
      for (var frame = 0; frame < 5 && first.evaluate().isEmpty; frame++) {
        await tester.pump();
      }
      expect(shownBrightness(tester, first), Brightness.dark);
    });
  }

  appTest('a later theme change cross-fades', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pump(tester);
    Color surface() => Theme.of(tester.element(emailField)).colorScheme.surface;
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    await tester.pump(kThemeAnimationDuration ~/ 2);
    expect(surface(), isNot(ostojaTheme(Brightness.light).colorScheme.surface));
    expect(surface(), isNot(ostojaTheme(Brightness.dark).colorScheme.surface));
  });

  appTest('without a stored choice the app follows the system', (tester) async {
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await pump(tester);
    expect(shownBrightness(tester, emailField), Brightness.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(shownBrightness(tester, emailField), Brightness.dark);
  });

  appTest('a theme store that throws does not stop the start', (tester) async {
    settings.error = StateError('no storage');
    await pump(tester);
    expect(shownBrightness(tester, emailField), Brightness.light);
  });

  appTest('the theme choice survives sign-out', (tester) async {
    store.account = account;
    settings.theme = ThemeChoice.dark;
    await pump(tester);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(shownBrightness(tester, emailField), Brightness.dark);
    expect(settings.theme, ThemeChoice.dark);
  });

  appTest('empty store opens sign-in', (tester) async {
    await pump(tester);
    expect(find.text('Confirm and sign in'), findsNothing);
    expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
    final toToken = find.text('Sign in with an access token instead');
    await tester.ensureVisible(toToken);
    await tester.tap(toToken);
    await tester.pump();
    expect(find.widgetWithText(TextField, 'Access token'), findsOneWidget);
    expect(created, isEmpty);
  });

  LiveIdentity identity() => LiveIdentity(
    host: 'cloud.example.test',
    email: 'a@example.test',
    guid: Uint8List(16),
    authKey: Uint8List(16),
  );

  int switchesOn(WidgetTester tester) => tester
      .widgetList<Switch>(find.byType(Switch))
      .where((s) => s.value)
      .length;

  appTest('list shows a pushed value without a poll', (tester) async {
    store.account = account;
    liveStore.identity = identity();
    await pump(tester);
    expect(liveSource.calls, hasLength(1));
    expect(switchesOn(tester), 1);
    final lists = client.lists;
    liveSource.stream.add(const LiveConnected());
    liveSource.stream.add(
      const LiveValues({1: (state: SwitchState(on: true), online: true)}),
    );
    await tester.pump();
    await tester.pump();
    expect(switchesOn(tester), 2);
    expect(client.lists, lists);
  });

  appTest('an install with no identity never calls the source', (tester) async {
    store.account = account;
    await pump(tester);
    expect(find.text('Lamp'), findsOneWidget);
    expect(liveSource.calls, isEmpty);
  });

  appTest('sign-out clears the live identity', (tester) async {
    store.account = account;
    liveStore.identity = identity();
    await pump(tester);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(liveStore.clears, 1);
    expect(liveStore.identity, isNull);
  });

  appTest('stored account opens the channel list', (tester) async {
    store.account = account;
    await pump(tester);
    expect(find.text('Lamp'), findsOneWidget);
    expect(created, [account]);
  });

  appTest('signing in creates a repository for that account', (tester) async {
    await pump(tester);
    await signIn(tester);
    expect(find.text('Lamp'), findsOneWidget);
    expect(store.account, account);
    expect(created, [account]);
    expect(closed, isEmpty);
  });

  appTest('tapping a thermometer tile opens its history screen', (
    tester,
  ) async {
    store.account = account;
    await pump(tester);
    await tester.tap(find.text('Garden thermometer'));
    await tester.pumpAndSettle();
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.text('Garden thermometer'),
      ),
      findsOneWidget,
    );
  });

  appTest('tapping a cover card opens the cover screen', (tester) async {
    store.account = account;
    await pump(tester);
    await tester.tap(find.text('Terrace blind'));
    await tester.pumpAndSettle();
    expect(find.byType(CoverScreen), findsOneWidget);
  });

  appTest('tapping a light card opens the light screen', (tester) async {
    store.account = account;
    await pump(tester);
    await tester.tap(find.text('Hall dimmer'));
    await tester.pumpAndSettle();
    expect(find.byType(LightScreen), findsOneWidget);
  });

  appTest('the bar shows the five tabs, Channels first', (tester) async {
    store.account = account;
    await pump(tester);
    final bar = find.byType(NavigationBar);
    for (final label in [
      'Channels',
      'Groups',
      'Scenes',
      'Schedules',
      'Manage',
    ]) {
      expect(
        find.descendant(of: bar, matching: find.text(label)),
        findsOneWidget,
      );
    }
    expect(find.text('Lamp'), findsOneWidget);
    expect(find.byTooltip('Sign out'), findsOneWidget);
    for (final tab in ['Groups', 'Scenes', 'Schedules', 'Manage']) {
      await tester.tap(find.descendant(of: bar, matching: find.text(tab)));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Sign out'), findsOneWidget);
      expect(
        find.descendant(of: find.byType(AppBar), matching: find.text(tab)),
        findsOneWidget,
      );
    }
  });

  Future<void> openManage(WidgetTester tester) async {
    store.account = account;
    await pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Manage'),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openRow(WidgetTester tester, String title) async {
    await tester.tap(find.widgetWithText(ListTile, title));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  Finder titled(String title) =>
      find.descendant(of: find.byType(AppBar), matching: find.text(title));

  /// [text] on the detail of a [T]; one that found no item shows none of it.
  Finder onDetail<T>(String text) => find.descendant(
    of: find.byType(ManageDetailScreen<T>),
    matching: find.text(text),
  );

  void linkedItems() {
    management.devices = const [
      Device(
        id: 1,
        enabled: true,
        name: 'Boiler box',
        location: LinkedItem(id: 2, caption: 'Cellar'),
      ),
    ];
    management.locations = const [
      ManagedLocation(
        id: 2,
        enabled: true,
        caption: 'Cellar',
        devices: [LinkedItem(id: 1, caption: 'Boiler box')],
        accessIds: [LinkedItem(id: 3, caption: 'Family')],
      ),
    ];
    management.accessIds = const [
      AccessId(
        id: 3,
        enabled: true,
        caption: 'Family',
        clientApps: [LinkedItem(id: 4, caption: 'Kitchen tablet')],
      ),
    ];
    management.clientApps = const [
      ClientApp(id: 4, enabled: true, name: 'Kitchen tablet'),
    ];
  }

  appTest('a device and its location open, and back goes through each', (
    tester,
  ) async {
    linkedItems();
    await openManage(tester);
    await openRow(tester, 'Devices');
    expect(titled('Devices'), findsOneWidget);
    await openRow(tester, 'Boiler box');
    expect(onDetail<Device>('Boiler box'), findsOneWidget);
    await openRow(tester, 'Cellar');
    expect(onDetail<ManagedLocation>('Cellar'), findsOneWidget);
    await back(tester);
    expect(find.byType(ManageDetailScreen<Device>), findsOneWidget);
    await back(tester);
    expect(find.byType(ManageListScreen<Device>), findsOneWidget);
    await back(tester);
    expect(find.byType(ManageScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  appTest('links open the detail of each kind', (tester) async {
    linkedItems();
    await openManage(tester);
    await openRow(tester, 'Locations');
    await openRow(tester, 'Cellar');
    expect(onDetail<ManagedLocation>('Cellar'), findsOneWidget);
    await openRow(tester, 'Family');
    expect(onDetail<AccessId>('Family'), findsOneWidget);
    await openRow(tester, 'Kitchen tablet');
    expect(onDetail<ClientApp>('Kitchen tablet'), findsOneWidget);
    await back(tester);
    await back(tester);
    await openRow(tester, 'Boiler box');
    expect(onDetail<Device>('Boiler box'), findsOneWidget);
  });

  appTest('each row of the tab opens its screen', (tester) async {
    management.notifications = const [
      CloudNotification(id: 5, title: 'Leak', body: 'Water in the cellar'),
    ];
    management.account = const AccountDetails(email: 'owner@example.test');
    await openManage(tester);
    for (final (title, screen) in [
      ('Devices', ManageListScreen<Device>),
      ('Locations', ManageListScreen<ManagedLocation>),
      ('Client apps', ManageListScreen<ClientApp>),
      ('Access identifiers', ManageListScreen<AccessId>),
      ('Notifications', ManageListScreen<CloudNotification>),
      ('Account', ManageDetailScreen<AccountDetails>),
      ('Settings', SettingsScreen),
      ('About', AboutScreen),
    ]) {
      await openRow(tester, title);
      expect(find.byType(screen), findsOneWidget, reason: title);
      expect(titled(title), findsOneWidget);
      if (title == 'Account') {
        expect(onDetail<AccountDetails>('owner@example.test'), findsOneWidget);
      }
      if (title == 'Notifications') {
        await openRow(tester, 'Leak');
        expect(
          find.byType(ManageDetailScreen<CloudNotification>),
          findsOneWidget,
        );
        await back(tester);
      }
      await back(tester);
      expect(find.byType(ManageScreen), findsOneWidget);
    }
  });

  appTest('Settings changes the theme of the app', (tester) async {
    await openManage(tester);
    await openRow(tester, 'Settings');
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
    expect(settings.theme, ThemeChoice.dark);
    expect(
      shownBrightness(tester, find.byType(SettingsScreen)),
      Brightness.dark,
    );
  });

  appTest('nothing is requested before a view is opened', (tester) async {
    await openManage(tester);
    await tester.pump(const Duration(minutes: 2));
    expect(management.calls, 0);
    await openRow(tester, 'Devices');
    expect(management.calls, 1);
  });

  appTest('only the top management screen loads', (tester) async {
    linkedItems();
    await openManage(tester);
    await openRow(tester, 'Devices');
    await openRow(tester, 'Boiler box');
    await openRow(tester, 'Cellar');

    // Every screen loads each 60 s, so one more call is one screen polling.
    Future<int> callsInAMinute() async {
      final before = management.calls;
      await tester.pump(const Duration(seconds: 61));
      return management.calls - before;
    }

    expect(await callsInAMinute(), 1);
    await back(tester);
    expect(await callsInAMinute(), 1);
    await back(tester);
    expect(await callsInAMinute(), 1);
  });

  appTest('a refusal on a view ends at sign-in, with no Manage route left', (
    tester,
  ) async {
    linkedItems();
    await openManage(tester);
    await openRow(tester, 'Devices');
    await openRow(tester, 'Boiler box');
    management.error = const Unauthorized('token revoked');
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(emailField, findsOneWidget);
    expect(find.text('token revoked'), findsOneWidget);
    expect(store.account, isNull);
    for (final screen in [
      HomeScreen,
      ManageScreen,
      ManageListScreen<Device>,
      ManageDetailScreen<Device>,
    ]) {
      expect(find.byType(screen, skipOffstage: false), findsNothing);
    }
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    expect(navigator.canPop(), isFalse);
  });

  appTest('Sign out on the Manage tab ends at sign-in', (tester) async {
    await openManage(tester);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(emailField, findsOneWidget);
    expect(store.account, isNull);
    expect(closed, [account]);
  });

  appTest('only the shown tab polls', (tester) async {
    store.account = account;
    await pump(tester);
    final bar = find.byType(NavigationBar);
    expect((client.lists, groups.lists, scenes.lists), (1, 0, 0));
    await tester.pump(const Duration(seconds: 10));
    expect((client.lists, groups.lists, scenes.lists), (2, 0, 0));

    await tester.tap(find.descendant(of: bar, matching: find.text('Groups')));
    await tester.pump();
    expect(groups.lists, 1);
    await tester.pump(const Duration(seconds: 10));
    expect((client.lists, groups.lists, scenes.lists), (2, 2, 0));

    await tester.tap(find.descendant(of: bar, matching: find.text('Channels')));
    await tester.pump();
    expect(client.lists, 3);
    await tester.pump(const Duration(seconds: 10));
    expect((client.lists, groups.lists, scenes.lists), (4, 2, 0));
  });

  appTest('a pushed screen pauses the shown tab and resumes it', (
    tester,
  ) async {
    store.account = account;
    await pump(tester);
    final bar = find.byType(NavigationBar);
    await tester.tap(find.descendant(of: bar, matching: find.text('Scenes')));
    await tester.pump();
    expect(scenes.lists, 1);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('on'))),
    );
    await tester.pumpAndSettle();
    final before = (client.lists, groups.lists, scenes.lists);
    await tester.pump(const Duration(seconds: 30));
    expect((client.lists, groups.lists, scenes.lists), before);
    nav.pop();
    await tester.pumpAndSettle();
    expect(scenes.lists, 2);
  });

  appTest('a pushed screen pauses the Schedules tab and resumes it', (
    tester,
  ) async {
    store.account = account;
    await pump(tester);
    final bar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: bar, matching: find.text('Schedules')),
    );
    await tester.pump();
    expect(schedules.lists, 1);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    nav.push(
      MaterialPageRoute<void>(builder: (_) => const Scaffold(body: Text('on'))),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));
    expect(schedules.lists, 1);
    nav.pop();
    await tester.pumpAndSettle();
    expect(schedules.lists, 2);
  });

  appTest('sign-out stops every poll', (tester) async {
    store.account = account;
    await pump(tester);
    final bar = find.byType(NavigationBar);
    await tester.tap(
      find.descendant(of: bar, matching: find.text('Schedules')),
    );
    await tester.pump();
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    final before = (client.lists, groups.lists, scenes.lists, schedules.lists);
    await tester.pump(const Duration(seconds: 60));
    expect((client.lists, groups.lists, scenes.lists, schedules.lists), before);
    expect(closed, [account]);
  });

  appTest('unauthorized from the Scenes tab signs out', (tester) async {
    store.account = account;
    scenes.error = const Unauthorized('token revoked');
    await pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Scenes'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
    expect(find.textContaining('token revoked'), findsOneWidget);
    expect(store.account, isNull);
  });

  appTest('unauthorized from the Schedules tab signs out', (tester) async {
    store.account = account;
    schedules.error = const Unauthorized('token revoked');
    await pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Schedules'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
    expect(find.textContaining('token revoked'), findsOneWidget);
    expect(store.account, isNull);
  });

  appTest('sign-out returns to sign-in and clears the store', (tester) async {
    store.account = account;
    await pump(tester);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
    expect(find.text('Lamp'), findsNothing);
    expect(store.account, isNull);
    expect(closed, [account]);
  });

  appTest('sign-out clears the session history; a new sign-in gets a new one', (
    tester,
  ) async {
    store.account = account;
    await pump(tester);
    expect(histories, hasLength(1));
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(histories.single.cleared, isTrue);
    await signIn(tester);
    expect(histories, hasLength(2));
    expect(histories.last.cleared, isFalse);
  });

  appTest('unauthorized clears the session history', (tester) async {
    store.account = account;
    client.listFailure = const Unauthorized('token revoked');
    await pump(tester);
    expect(histories.single.cleared, isTrue);
  });

  appTest('unauthorized replaces the stack with sign-in', (tester) async {
    store.account = account;
    client.listFailure = const Unauthorized('token revoked');
    await pump(tester);
    expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
    expect(find.textContaining('token revoked'), findsOneWidget);
    expect(store.account, isNull);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    expect(nav.canPop(), isFalse);
  });

  appTest('unreadable store opens sign-in with a fixed reason', (tester) async {
    store.loadFails = true;
    await pump(tester);
    expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
    expect(
      find.text('Could not read the saved sign-in. Sign in again.'),
      findsOneWidget,
    );
    expect(find.textContaining('secret-token-text'), findsNothing);
    expect(store.clears, 1);
  });

  appTest('unreadable store clears the live identity too', (tester) async {
    store.loadFails = true;
    liveStore.identity = identity();
    await pump(tester);
    expect(liveStore.identity, isNull);
  });

  appTest('unreadable store still opens sign-in when clear fails', (
    tester,
  ) async {
    store.loadFails = true;
    store.clearFails = true;
    await pump(tester);
    expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
  });

  appTest('sign-out lands on sign-in even when clearing fails', (tester) async {
    store.account = account;
    store.clearFails = true;
    await pump(tester);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
    expect(find.text('Lamp'), findsNothing);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    expect(nav.canPop(), isFalse);
  });

  appTest('unauthorized lands on sign-in even when clearing fails', (
    tester,
  ) async {
    store.account = account;
    store.clearFails = true;
    client.listFailure = const Unauthorized('token revoked');
    await pump(tester);
    expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
    expect(find.textContaining('token revoked'), findsOneWidget);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    expect(nav.canPop(), isFalse);
  });

  appTest('a failed sign-in then a different token closes the first client', (
    tester,
  ) async {
    client.verifyFailure = const Unauthorized('token revoked');
    await pump(tester);
    await signIn(tester);
    expect(find.text('token revoked'), findsOneWidget);
    expect(created, [account]);
    expect(closed, isEmpty);

    final otherCloud = base64.encode(utf8.encode('https://other.example.test'));
    final other = CloudAccount(
      baseUrl: Uri.parse('https://other.example.test'),
      token: 'FAKE-OTHER-TOKEN.$otherCloud',
    );
    await signIn(tester, other);

    expect(created, [account, other]);
    expect(closed, [account]);
  });

  appTest('closing the app closes a client left pending by sign-in', (
    tester,
  ) async {
    client.verifyFailure = const Unauthorized('token revoked');
    await pump(tester);
    await signIn(tester);
    expect(closed, isEmpty);

    await tester.pumpWidget(const SizedBox());
    expect(closed, [account]);
  });

  group('saved token check', () {
    appTest('a token lacking channels_rw ends on sign-in, all cleared', (
      tester,
    ) async {
      store.account = account;
      client.scopes = requiredScopes.difference({'channels_rw'});
      await pump(tester);
      expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
      expect(
        find.text(
          'The token lacks required scopes: channels_rw. '
          'Make a new token in Supla Cloud and sign in with it.',
        ),
        findsOneWidget,
      );
      expect(store.account, isNull);
      expect(histories.single.cleared, isTrue);
      expect(closed, [account]);
    });

    appTest('Unauthorized ends on sign-in with its message', (tester) async {
      store.account = account;
      client.verifyFailure = const Unauthorized('token revoked');
      await pump(tester);
      expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
      expect(find.text('token revoked'), findsOneWidget);
      expect(store.account, isNull);
      expect(histories.single.cleared, isTrue);
    });

    for (final failure in [
      const NotReachable('offline'),
      const ServerError('boom'),
    ]) {
      appTest('${failure.runtimeType} leaves the list and clears nothing', (
        tester,
      ) async {
        store.account = account;
        client.verifyFailure = failure;
        await pump(tester);
        expect(find.text('Lamp'), findsOneWidget);
        expect(store.account, account);
        expect(histories.single.cleared, isFalse);
      });
    }

    appTest('a slow check does not delay the first list load', (tester) async {
      store.account = account;
      client.verifyGate = Completer();
      await pump(tester);
      expect(find.text('Lamp'), findsOneWidget);
      client.verifyGate = null;
    });

    appTest('a fresh sign-in does not check again', (tester) async {
      await pump(tester);
      await signIn(tester);
      expect(find.text('Lamp'), findsOneWidget);
      expect(client.verifies, 1);
    });

    appTest('a check ending after sign-out leaves a later session', (
      tester,
    ) async {
      store.account = account;
      final gate = client.verifyGate = Completer();
      await pump(tester);
      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      await signIn(tester);
      expect(find.text('Lamp'), findsOneWidget);

      gate.complete({'channels_r'});
      await tester.pumpAndSettle();
      expect(find.text('Lamp'), findsOneWidget);
      expect(store.account, account);
    });
  });

  group('management lock', () {
    // Its cloud differs from the default sign-in server.
    final svr = Uri.parse('https://svr1.supla.org');
    final svrAccount = CloudAccount(
      baseUrl: svr,
      token: 'FAKE-TOKEN-NOT-REAL.${base64.encode(utf8.encode('$svr'))}',
    );

    FakePasswordSignIn fakeSignIn() => FakePasswordSignIn(
      session: WebappSession(
        baseUrl: svr,
        token: 'webapp',
        expiresIn: const Duration(minutes: 20),
      ),
      token: svrAccount.token,
    );

    ManagementLock lockOf(WidgetTester tester) =>
        tester.widget<HomeScreen>(find.byType(HomeScreen)).management;

    Future<ManagementLock> unlock(
      WidgetTester tester,
      FakePasswordSignIn fake,
    ) async {
      final lock = lockOf(tester);
      fake.signInServers.clear();
      await lock.unlock('a@example.test', 'pw');
      await tester.pump();
      return lock;
    }

    appTest('a saved start unlocks on the account\'s own cloud', (
      tester,
    ) async {
      store.account = svrAccount;
      final fake = fakeSignIn();
      await pump(tester, signInFactory: () => fake);
      final lock = await unlock(tester, fake);
      expect(fake.signInServers, [svr]);
      expect(lock.session?.token, 'webapp');
      expect(find.text('Management unlocked'), findsOneWidget);
    });

    appTest('a fresh e-mail sign-in unlocks on the account\'s own cloud', (
      tester,
    ) async {
      final fake = fakeSignIn();
      await pump(tester, live: false, signInFactory: () => fake);
      await tester.enterText(find.widgetWithText(TextField, 'E-mail'), 'a@b.c');
      await tester.enterText(find.widgetWithText(TextField, 'Password'), 'pw');
      await tester.pump();
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.tap(find.widgetWithText(FilledButton, 'Sign in'));
      await tester.pumpAndSettle();
      expect(fake.signInServers, [Uri.parse('https://cloud.supla.org')]);
      final lock = await unlock(tester, fake);
      expect(fake.signInServers, [svr]);
      expect(lock.session?.token, 'webapp');
    });

    appTest('sign-out revokes and does not wait for the answer', (
      tester,
    ) async {
      store.account = svrAccount;
      final fake = _HangingRevoke(fakeSignIn());
      await pump(tester, signInFactory: () => fake);
      await unlock(tester, fake);
      await tester.tap(find.byTooltip('Sign out'));
      await tester.pumpAndSettle();
      expect(fake.asked, ['webapp']);
      expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
      expect(store.account, isNull);
    });

    appTest('a PAT refused during unlock ends at sign-in', (tester) async {
      store.account = svrAccount;
      final fake = fakeSignIn();
      await pump(tester, signInFactory: () => fake);
      fake.accountIdErrors[svrAccount.token] = const Unauthorized(
        'token revoked',
      );
      await expectLater(
        lockOf(tester).unlock('a@example.test', 'pw'),
        throwsA(isA<Unauthorized>()),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
      expect(find.text('token revoked'), findsOneWidget);
      expect(store.account, isNull);
      expect(fake.calls, isNot(contains('signIn')));
    });

    appTest('a PAT refused by a list also locks', (tester) async {
      store.account = svrAccount;
      final fake = fakeSignIn();
      await pump(tester, signInFactory: () => fake);
      final lock = await unlock(tester, fake);
      scenes.error = const Unauthorized('token revoked');
      await tester.tap(
        find.descendant(
          of: find.byType(NavigationBar),
          matching: find.text('Scenes'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'E-mail'), findsOneWidget);
      expect(lock.session, isNull);
      expect(fake.revoked, ['webapp']);
    });
  });

  appTest('registers the RouteObserver', (tester) async {
    await pump(tester);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.navigatorObservers!.whereType<RouteObserver>(), hasLength(1));
  });

  appTest('follows the system light and dark theme', (tester) async {
    await pump(tester);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.brightness, Brightness.light);
    expect(app.darkTheme!.brightness, Brightness.dark);
    expect(app.themeMode, ThemeMode.system);
  });
}
