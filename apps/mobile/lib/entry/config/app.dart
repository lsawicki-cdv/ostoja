import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../domain/entities/channel.dart';
import '../../domain/entities/cloud_account.dart';
import '../../domain/entities/theme_choice.dart';
import '../../domain/errors/errors.dart';
import '../../domain/repositories/access_token_store.dart';
import '../../domain/repositories/channel_group_repository.dart';
import '../../domain/repositories/channel_repository.dart';
import '../../domain/repositories/cloud_account_verifier.dart';
import '../../domain/repositories/history_store.dart';
import '../../domain/repositories/live_channel_source.dart';
import '../../domain/repositories/live_identity_store.dart';
import '../../domain/repositories/live_registration.dart';
import '../../domain/repositories/management_repository.dart';
import '../../domain/repositories/measurement_log_repository.dart';
import '../../domain/repositories/password_sign_in.dart';
import '../../domain/repositories/cloud_schedule_repository.dart';
import '../../domain/repositories/scene_repository.dart';
import '../../domain/repositories/settings_store.dart';
import '../../domain/repositories/user_icon_repository.dart';
import '../../use_cases/check_saved_token.dart';
import '../../use_cases/decode_cloud_account.dart';
import '../../use_cases/execute_channel_action.dart';
import '../../use_cases/execute_group_action.dart';
import '../../use_cases/disable_cloud_schedule.dart';
import '../../use_cases/enable_cloud_schedule.dart';
import '../../use_cases/interrupt_scene.dart';
import '../../use_cases/list_access_ids.dart';
import '../../use_cases/list_client_apps.dart';
import '../../use_cases/list_devices.dart';
import '../../use_cases/list_locations.dart';
import '../../use_cases/list_notifications.dart';
import '../../use_cases/read_account_details.dart';
import '../../use_cases/list_cloud_schedules.dart';
import '../../use_cases/list_channel_groups.dart';
import '../../use_cases/list_channels.dart';
import '../../use_cases/list_scenes.dart';
import '../../use_cases/load_theme.dart';
import '../../use_cases/run_scene.dart';
import '../../use_cases/build_history_chart.dart';
import '../../use_cases/load_user_icons.dart';
import '../../use_cases/prune_history.dart';
import '../../use_cases/read_stored_history.dart';
import '../../use_cases/sync_channel_history.dart';
import '../../use_cases/refresh_channel_states.dart';
import '../../use_cases/rename_channel.dart';
import '../../use_cases/save_access_token.dart';
import '../../use_cases/save_schedule.dart';
import '../../use_cases/save_theme.dart';
import '../../use_cases/set_thermostat_temperature.dart';
import '../../use_cases/sign_out.dart';
import '../../use_cases/register_live_updates.dart';
import '../../use_cases/watch_live_values.dart';
import '../adapters/supla_cloud_rest_client.dart';
import '../flutter/about/about_screen.dart';
import '../flutter/channels/channel_list_controller.dart';
import '../flutter/channels/channel_list_screen.dart';
import '../flutter/groups/group_list_controller.dart';
import '../flutter/groups/group_list_screen.dart';
import '../flutter/history/history_controller.dart';
import '../flutter/history/history_screen.dart';
import '../flutter/home/home_screen.dart';
import '../flutter/live_controller.dart';
import '../flutter/management/manage_detail_screen.dart';
import '../flutter/management/manage_list_screen.dart';
import '../flutter/management/manage_screen.dart';
import '../flutter/management/manage_views.dart';
import '../flutter/management/management_lock.dart';
import '../flutter/lights/light_screen.dart';
import '../flutter/pending_tracker.dart';
import '../flutter/cloud_schedules/cloud_schedule_list_controller.dart';
import '../flutter/cloud_schedules/cloud_schedule_list_screen.dart';
import '../flutter/scenes/scene_list_controller.dart';
import '../flutter/scenes/scene_list_screen.dart';
import '../flutter/settings/settings_screen.dart';
import '../flutter/settings/theme_controller.dart';
import '../flutter/sign_in/sign_in_controller.dart';
import '../flutter/sign_in/sign_in_screen.dart';
import '../flutter/meters/meter_screen.dart';
import '../flutter/thermostat/thermostat_screen.dart';
import '../flutter/covers/cover_screen.dart';
import '../flutter/ui/theme.dart';

/// What the app needs from the cloud for one account.
typedef CloudClient = ({
  ChannelRepository repository,
  CloudAccountVerifier verifier,
  UserIconRepository icons,
  MeasurementLogRepository logs,
  SceneRepository scenes,
  ChannelGroupRepository groups,
  CloudScheduleRepository cloudSchedules,
  ManagementRepository management,
  void Function() close,
});

/// Builds the client for an account; one per signed-in account.
typedef ClientFactory = CloudClient Function(CloudAccount account);

/// A [ClientFactory] whose [SuplaCloudRestClient]s use the client that
/// [newHttpClient] returns, one per account.
ClientFactory restClientFactoryWith(http.Client Function() newHttpClient) {
  return (account) {
    final client = SuplaCloudRestClient(account, httpClient: newHttpClient());
    return (
      repository: client,
      verifier: client,
      icons: client,
      logs: client,
      scenes: client.scenes,
      groups: client.groups,
      cloudSchedules: client.cloudSchedules,
      management: client.management,
      close: client.close,
    );
  };
}

/// The production factory: one [SuplaCloudRestClient] per account.
final ClientFactory restClientFactory = restClientFactoryWith(http.Client.new);

/// The composition root: wires adapters, use cases and controllers by hand.
class OstojaApp extends StatefulWidget {
  OstojaApp({
    super.key,
    required this.store,
    required this.settingsStore,
    required this.clientFactory,
    required this.passwordSignInFactory,
    required this.liveIdentityStore,
    this.liveRegistrationFactory,
    this.liveSourceFactory,
    Uri? defaultSignInServer,
    required this.historyStoreFactory,
    this.allowCleartext = false,
    this.allowOtherServer = true,
  }) : assert(
         (liveRegistrationFactory == null) == (liveSourceFactory == null),
         'live factories come together',
       ),
       defaultSignInServer = defaultSignInServer ?? suplaCloud;

  final AccessTokenStore store;

  /// Keeps the settings; they survive sign-out.
  final SettingsStore settingsStore;
  final ClientFactory clientFactory;

  /// Builds a client for one e-mail sign-in, management unlock or revoke.
  final PasswordSignIn Function() passwordSignInFactory;
  final Uri defaultSignInServer;

  /// Keeps the identity for the live-data connection.
  final LiveIdentityStore liveIdentityStore;

  /// Builds a registration client for one sign-in attempt; null: no live data.
  final LiveRegistration Function()? liveRegistrationFactory;

  /// Builds the source of one live-data subscription; null: no live data.
  final LiveChannelSource Function()? liveSourceFactory;

  /// Builds the history store; one per signed-in session.
  final HistoryStore Function() historyStoreFactory;
  final bool allowCleartext;

  /// False hides the sign-in screen's "Other server" button.
  final bool allowOtherServer;

  @override
  State<OstojaApp> createState() => _OstojaAppState();
}

class _OstojaAppState extends State<OstojaApp> {
  final _navigator = GlobalKey<NavigatorState>();
  final _observer = RouteObserver<ModalRoute<void>>();
  bool _inList = false;
  bool _themeLoaded = false;
  // Client built while signing in; the list reuses it for the same account.
  CloudAccount? _pendingAccount;
  CloudClient? _pending;
  // The signed-in session's history store; cleared by SignOut in _leave.
  HistoryStore? _history;
  late final ThemeController _theme = ThemeController(
    loadTheme: LoadTheme(widget.settingsStore),
    saveTheme: SaveTheme(widget.settingsStore),
  );

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _theme.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    await _theme.load();
    if (!mounted) return;
    setState(() => _themeLoaded = true);
    CloudAccount? account;
    String? reason;
    try {
      account = await widget.store.load();
    } on Object {
      // Unreadable saved sign-in: drop it, never echo the error.
      reason = 'Could not read the saved sign-in. Sign in again.';
      try {
        await widget.store.clear();
      } on Object {
        // Best effort.
      }
      try {
        await widget.liveIdentityStore.clearIdentity();
      } on Object {
        // Best effort.
      }
    }
    // The navigator exists only after the first frame.
    if (_navigator.currentState == null) {
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!mounted) return;
    account == null
        ? _showSignIn(reason: reason)
        : _showList(account, checkToken: true);
  }

  /// Replaces the whole stack so no old route can resume with a dead token.
  void _replaceStack(Widget screen) {
    _navigator.currentState!.pushAndRemoveUntil(
      MaterialPageRoute<void>(builder: (_) => screen),
      (_) => false,
    );
  }

  void _showSignIn({String? reason}) {
    _inList = false;
    final verifier = _PerAccountVerifier((a) => _pendingClient(a).verifier);
    final decode = DecodeCloudAccount(allowCleartext: widget.allowCleartext);
    final registration = widget.liveRegistrationFactory;
    final controller = SignInController(
      decodeCloudAccount: decode,
      saveAccessToken: SaveAccessToken(verifier, widget.store),
      store: widget.store,
      passwordSignInFactory: widget.passwordSignInFactory,
      defaultSignInServer: widget.defaultSignInServer,
      registerLiveUpdates: registration == null
          ? null
          : () => RegisterLiveUpdates(
              registration(),
              widget.liveIdentityStore,
              widget.store,
            ),
      onSignedIn: (account) => _showList(account, checkToken: false),
    )..error = reason;
    _replaceStack(
      _Owner(
        dispose: () {
          controller.dispose();
          _dropPending();
        },
        child: SignInScreen(
          controller: controller,
          allowOtherServer: widget.allowOtherServer,
        ),
      ),
    );
  }

  CloudClient _pendingClient(CloudAccount account) {
    if (_pending == null || _pendingAccount != account) {
      _dropPending();
      _pendingAccount = account;
      _pending = widget.clientFactory(account);
    }
    return _pending!;
  }

  void _dropPending() {
    _pending?.close();
    _pending = null;
    _pendingAccount = null;
  }

  /// [checkToken]: a saved token is re-checked; a fresh sign-in just was.
  void _showList(CloudAccount account, {required bool checkToken}) {
    _inList = true;
    final client = _pendingClient(account);
    // Ownership passes to the signed-in part, which closes it.
    _pending = null;
    _pendingAccount = null;
    _history = widget.historyStoreFactory();
    _replaceStack(
      _SignedIn(
        account: checkToken ? account : null,
        liveAccount: account,
        liveIdentityStore: widget.liveIdentityStore,
        liveSource: widget.liveSourceFactory?.call(),
        tokens: widget.store,
        passwordSignInFactory: widget.passwordSignInFactory,
        client: client,
        history: _history!,
        theme: _theme,
        observer: _observer,
        onUnauthorized: (reason) => _leave(reason: reason),
        onSignOut: () => _leave(),
      ),
    );
  }

  /// Idempotent: the cloud can report a revoked token more than once.
  Future<void> _leave({String? reason}) async {
    if (!_inList) return;
    _inList = false;
    final history = _history!;
    _history = null;
    try {
      await SignOut(widget.store, widget.liveIdentityStore, history)();
    } on Object {
      // Leave the list anyway; the token must not stay usable on screen.
    }
    if (mounted) _showSignIn(reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    // Built once the theme is known, so the first screen does not fade from
    // another one.
    if (!_themeLoaded) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: _theme,
      builder: (context, _) => MaterialApp(
        title: 'Ostoja',
        theme: ostojaTheme(Brightness.light),
        darkTheme: ostojaTheme(Brightness.dark),
        themeMode: switch (_theme.choice) {
          ThemeChoice.system => ThemeMode.system,
          ThemeChoice.light => ThemeMode.light,
          ThemeChoice.dark => ThemeMode.dark,
        },
        navigatorKey: _navigator,
        navigatorObservers: [_observer],
        home: const Scaffold(body: Center(child: CircularProgressIndicator())),
      ),
    );
  }
}

/// Builds a verifier for the account being signed in.
class _PerAccountVerifier implements CloudAccountVerifier {
  const _PerAccountVerifier(this._forAccount);

  final CloudAccountVerifier Function(CloudAccount account) _forAccount;

  @override
  Future<Set<String>> verify(CloudAccount account) =>
      _forAccount(account).verify(account);
}

/// Runs [dispose] when its route leaves the tree.
class _Owner extends StatefulWidget {
  const _Owner({required this.dispose, required this.child});

  final VoidCallback dispose;
  final Widget child;

  @override
  State<_Owner> createState() => _OwnerState();
}

class _OwnerState extends State<_Owner> {
  @override
  void dispose() {
    widget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Owns the signed-in controller and tracker; disposes both when the route
/// is removed (sign-out or revoked token).
class _SignedIn extends StatefulWidget {
  const _SignedIn({
    required this.account,
    required this.liveAccount,
    required this.liveIdentityStore,
    required this.liveSource,
    required this.tokens,
    required this.passwordSignInFactory,
    required this.client,
    required this.history,
    required this.theme,
    required this.observer,
    required this.onUnauthorized,
    required this.onSignOut,
  });

  /// The saved account to re-check at start; null after a fresh sign-in.
  final CloudAccount? account;
  final CloudAccount liveAccount;
  final LiveIdentityStore liveIdentityStore;
  final LiveChannelSource? liveSource;
  final AccessTokenStore tokens;
  final PasswordSignIn Function() passwordSignInFactory;
  final CloudClient client;
  final HistoryStore history;
  final ThemeController theme;
  final RouteObserver<ModalRoute<void>> observer;
  final void Function(String reason) onUnauthorized;
  final VoidCallback onSignOut;

  @override
  State<_SignedIn> createState() => _SignedInState();
}

class _SignedInState extends State<_SignedIn> {
  late final PendingTracker _tracker = PendingTracker();
  late final PendingTracker _groupTracker = PendingTracker();
  late final GroupListController _groups = GroupListController(
    listGroups: ListChannelGroups(widget.client.groups),
    executeAction: ExecuteGroupAction(widget.client.groups),
    loadUserIcons: LoadUserIcons(widget.client.icons),
    tracker: _groupTracker,
    onUnauthorized: widget.onUnauthorized,
  );
  late final SceneListController _scenes = SceneListController(
    listScenes: ListScenes(widget.client.scenes),
    runScene: RunScene(widget.client.scenes),
    interruptScene: InterruptScene(widget.client.scenes),
    loadUserIcons: LoadUserIcons(widget.client.icons),
    onUnauthorized: widget.onUnauthorized,
  );
  late final CloudScheduleListController _schedules =
      CloudScheduleListController(
        listCloudSchedules: ListCloudSchedules(widget.client.cloudSchedules),
        enableCloudSchedule: EnableCloudSchedule(widget.client.cloudSchedules),
        disableCloudSchedule: DisableCloudSchedule(
          widget.client.cloudSchedules,
        ),
        onUnauthorized: widget.onUnauthorized,
      );
  late final ChannelListController _controller = ChannelListController(
    listChannels: ListChannels(widget.client.repository),
    refreshStates: RefreshChannelStates(widget.client.repository),
    loadUserIcons: LoadUserIcons(widget.client.icons),
    pruneHistory: PruneHistory(widget.history),
    executeAction: ExecuteChannelAction(widget.client.repository),
    setTemperature: SetThermostatTemperature(widget.client.repository),
    renameChannel: RenameChannel(widget.client.repository),
    saveSchedule: SaveSchedule(widget.client.repository),
    tracker: _tracker,
    onUnauthorized: widget.onUnauthorized,
  );

  late final ManagementLock _management = ManagementLock(
    account: widget.liveAccount,
    signInFactory: widget.passwordSignInFactory,
    onUnauthorized: widget.onUnauthorized,
  );

  late final LiveController? _live = widget.liveSource == null
      ? null
      : LiveController(
          list: _controller,
          account: widget.liveAccount,
          watch: WatchLiveValues(
            widget.liveIdentityStore,
            widget.liveSource!,
            widget.tokens,
          ).call,
        );

  @override
  void initState() {
    super.initState();
    _live?.bindLifecycle();
    final account = widget.account;
    if (account != null) _checkToken(account);
  }

  Future<void> _checkToken(CloudAccount account) async {
    String? reason;
    try {
      await CheckSavedToken(widget.client.verifier)(account);
      return;
    } on MissingScopes catch (e) {
      reason = missingScopesText(e);
    } on Unauthorized catch (e) {
      reason = e.message;
    } on Object {
      // Not reachable or a server error: the list shows its own errors.
      return;
    }
    // A late result must not sign out a later session.
    if (mounted) widget.onUnauthorized(reason);
  }

  @override
  void dispose() {
    _management.dispose();
    _live?.dispose();
    _controller.dispose();
    _groups.dispose();
    _scenes.dispose();
    _schedules.dispose();
    _tracker.dispose();
    _groupTracker.dispose();
    widget.client.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return HomeScreen(
      channelsPoll: _controller.poll,
      groupsPoll: _groups.poll,
      scenesPoll: _scenes.poll,
      schedulesPoll: _schedules.poll,
      management: _management,
      groups: GroupListScreen(
        controller: _groups,
        routeObserver: widget.observer,
        onSignOut: widget.onSignOut,
      ),
      scenes: SceneListScreen(
        controller: _scenes,
        routeObserver: widget.observer,
        onSignOut: widget.onSignOut,
      ),
      schedules: CloudScheduleListScreen(
        controller: _schedules,
        routeObserver: widget.observer,
        onSignOut: widget.onSignOut,
      ),
      channels: _channelList(context),
      manage: ManageScreen(onOpen: _openEntry, onSignOut: widget.onSignOut),
    );
  }

  void _push(Widget screen) =>
      Navigator.of(context)
          .push(MaterialPageRoute<void>(builder: (_) => screen));

  void _openEntry(ManageEntry entry) {
    final cloud = widget.client.management;
    switch (entry) {
      case ManageEntry.devices:
        _openList(devicesView, ListDevices(cloud).call);
      case ManageEntry.locations:
        _openList(locationsView, ListLocations(cloud).call);
      case ManageEntry.clientApps:
        _openList(clientAppsView, ListClientApps(cloud).call);
      case ManageEntry.accessIds:
        _openList(accessIdsView, ListAccessIds(cloud).call);
      case ManageEntry.notifications:
        _openList(notificationsView, ListNotifications(cloud).call);
      case ManageEntry.account:
        final read = ReadAccountDetails(cloud);
        _openDetail(accountView, () async => [await read()], 0);
      case ManageEntry.settings:
        _push(SettingsScreen(controller: widget.theme));
      case ManageEntry.about:
        _push(const AboutScreen());
    }
  }

  void _openList<T>(ManageView<T> view, Future<List<T>> Function() load) =>
      _push(
        ManageListScreen<T>(
          view: view,
          load: load,
          onUnauthorized: widget.onUnauthorized,
          routeObserver: widget.observer,
          onOpen: (item, items) =>
              _openDetail(view, load, view.id(item), initial: items),
        ),
      );

  void _openDetail<T>(
    ManageView<T> view,
    Future<List<T>> Function() load,
    int id, {
    List<T>? initial,
  }) => _push(
    ManageDetailScreen<T>(
      view: view,
      load: load,
      onUnauthorized: widget.onUnauthorized,
      routeObserver: widget.observer,
      id: id,
      initial: initial,
      onOpenLink: _openLink,
    ),
  );

  void _openLink(ManageLink link) {
    final cloud = widget.client.management;
    // Only links with a kind are tappable.
    switch (link.kind!) {
      case ManageKind.device:
        _openDetail(devicesView, ListDevices(cloud).call, link.id);
      case ManageKind.location:
        _openDetail(locationsView, ListLocations(cloud).call, link.id);
      case ManageKind.clientApp:
        _openDetail(clientAppsView, ListClientApps(cloud).call, link.id);
      case ManageKind.accessId:
        _openDetail(accessIdsView, ListAccessIds(cloud).call, link.id);
    }
  }

  Widget _channelList(BuildContext context) {
    return ChannelListScreen(
      controller: _controller,
      routeObserver: widget.observer,
      onSignOut: widget.onSignOut,
      onOpenThermostat: (channel) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              ThermostatScreen(controller: _controller, channelId: channel.id),
        ),
      ),
      onOpenMeter: (channel) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MeterScreen(
            controller: _controller,
            channelId: channel.id,
            onOpenHistory: () => _openHistory(channel),
          ),
        ),
      ),
      onOpenCover: (channel) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              CoverScreen(controller: _controller, channelId: channel.id),
        ),
      ),
      onOpenLight: (channel) => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) =>
              LightScreen(controller: _controller, channelId: channel.id),
        ),
      ),
      onOpenHistory: _openHistory,
    );
  }

  /// A new controller per visit, disposed when the route leaves the tree.
  void _openHistory(Channel channel) {
    final history = HistoryController(
      channelId: channel.id,
      function: channel.function,
      read: ReadStoredHistory(widget.history, DateTime.now),
      sync: SyncChannelHistory(
        widget.client.logs,
        widget.history,
        DateTime.now,
      ),
      build: const BuildHistoryChart(),
      now: DateTime.now,
      onCovered: _controller.poll.onCovered,
      onUnauthorized: widget.onUnauthorized,
    );
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _Owner(
          dispose: history.dispose,
          child: HistoryScreen(
            history: history,
            list: _controller,
            channelId: channel.id,
          ),
        ),
      ),
    );
  }
}
