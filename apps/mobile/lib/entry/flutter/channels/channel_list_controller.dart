import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/user_icon.dart';
import '../../../domain/entities/weekly_schedule.dart';
import '../../../domain/errors/errors.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../use_cases/apply_live_values.dart';
import '../../../use_cases/execute_channel_action.dart';
import '../../../use_cases/list_channels.dart';
import '../../../use_cases/load_user_icons.dart';
import '../../../use_cases/prune_history.dart';
import '../../../use_cases/refresh_channel_states.dart';
import '../../../use_cases/rename_channel.dart';
import '../../../use_cases/save_schedule.dart';
import '../../../use_cases/set_thermostat_temperature.dart';
import '../channel_texts.dart';
import '../pending_tracker.dart';
import '../poll_controller.dart';

/// State of the channel list: loads once, then refreshes states on each poll.
/// The caller owns it and must dispose it, which disposes the poll and its
/// lifecycle listener.
class ChannelListController extends ChangeNotifier {
  ChannelListController({
    required ListChannels listChannels,
    required this._refreshStates,
    required LoadUserIcons loadUserIcons,
    PruneHistory? pruneHistory,
    required ExecuteChannelAction executeAction,
    required this._setTemperature,
    required this._renameChannel,
    required this._saveSchedule,
    required this.tracker,
    required this.onUnauthorized,
  }) : _list = listChannels,
       _loadIcons = loadUserIcons,
       _prune = pruneHistory,
       _execute = executeAction {
    poll = PollController(_refresh);
  }

  final ListChannels _list;
  final RefreshChannelStates _refreshStates;
  final LoadUserIcons _loadIcons;
  final PruneHistory? _prune;
  final ExecuteChannelAction _execute;
  final SetThermostatTemperature _setTemperature;
  final RenameChannel _renameChannel;
  final SaveSchedule _saveSchedule;
  final PendingTracker tracker;

  /// Called with the reason when the cloud rejects the token.
  final void Function(String reason) onUnauthorized;

  late final PollController poll;

  List<Channel>? _channels;
  String? _banner;
  final _actionErrors = <int, String>{};
  bool _disposed = false;
  Map<int, UserIcon> _icons = const {};
  // Icon rounds still allowed this session: the first load and one retry.
  // The retry waits for the next successful poll.
  int _iconRounds = 2;
  bool _loadingIcons = false;
  int _generation = 0;
  // Counts reloads only, so a later reload wins over an earlier one.
  int _reloads = 0;
  // A reload failed: the next poll runs a full load.
  bool _reloadPending = false;
  bool _pruned = false;
  // The list the last `applyLive` produced; a reload or poll replaces it.
  List<Channel>? _pushed;

  bool get _replacedByPush => _pushed != null && identical(_channels, _pushed);

  /// Null until the first load succeeds.
  List<Channel>? get channels => _channels;

  /// User icons by id; empty until loaded, and for the whole session if the
  /// loads failed.
  Map<int, UserIcon> get icons => Map.unmodifiable(_icons);

  /// Banner text for a failed refresh or action; null when none.
  String? get banner => _banner;

  /// The message of the last rejected action on [channelId], if any.
  String? actionError(int channelId) => _actionErrors[channelId];

  Future<void> _refresh() async {
    final generation = ++_generation;
    final current = _channels;
    final full = current == null || _reloadPending;
    final reloads = _reloads;
    try {
      final fresh = full ? await _list() : await _refreshStates(current);
      if (!identical(_channels, current)) {
        // A reload made this result stale. A push made only the list stale:
        // the fetched states still confirm actions, as real cloud data.
        if (_replacedByPush) tracker.onRefresh(fresh, startedAt: generation);
        return;
      }
      _channels = fresh;
      // Only a full poll that no reload outlived or followed clears the flag.
      if (full && reloads == _reloads) _reloadPending = false;
      if (!_reloadPending) _banner = null;
      tracker.onRefresh(fresh, startedAt: generation);
    } on DomainError catch (e) {
      // A poll a reload outlived is stale; one a push outlived still failed.
      if (!identical(_channels, current) && !_replacedByPush) return;
      _handle(e);
      _notify();
      rethrow;
    }
    _notify();
    unawaited(_loadIconsOnce());
    unawaited(_pruneOnce());
  }

  /// Loads the list again after a write. A failure is handled like a failed
  /// poll and leaves the next poll to run a full load.
  Future<void> reload() async {
    final generation = ++_generation;
    final reload = ++_reloads;
    try {
      final fresh = await _list();
      if (reload != _reloads || _disposed) return;
      _channels = fresh;
      _reloadPending = false;
      _banner = null;
      tracker.onRefresh(fresh, startedAt: generation);
    } on DomainError catch (e) {
      if (reload != _reloads || _disposed) return;
      _reloadPending = true;
      _handle(e);
    }
    _notify();
  }

  Future<void> rename(Channel channel, String caption) =>
      _write(() => _renameChannel(channel.id, caption));

  Future<void> saveSchedule(Channel channel, WeeklySchedule edited) =>
      _write(() => _saveSchedule(channel, edited));

  /// Rethrows the use case's errors for the dialog or editor to show; only
  /// `Unauthorized` signs out. A write that succeeded returns normally even
  /// if the reload fails.
  Future<void> _write(Future<void> Function() write) async {
    try {
      await write();
    } on Conflict {
      await reload();
      rethrow;
    } on Unauthorized catch (e) {
      _handle(e);
      rethrow;
    }
    await reload();
  }

  /// Runs once, after the first successful load, and is not awaited. Errors
  /// are swallowed: the next app start prunes again.
  Future<void> _pruneOnce() async {
    if (_pruned || _prune == null || _disposed) return;
    _pruned = true;
    try {
      await _prune(_channels!, DateTime.now());
    } on Object {
      // Not shown.
    }
  }

  /// Started, not awaited, after a successful poll so it never delays polling. Errors are swallowed: cards keep their
  /// built-in icons and the polls report a real problem.
  Future<void> _loadIconsOnce() async {
    if (_iconRounds == 0 || _loadingIcons || _disposed) return;
    _loadingIcons = true;
    _iconRounds--;
    try {
      _icons = await _loadIcons(_channels!.map((c) => c.userIconId));
      _iconRounds = 0;
    } on Object {
      // Left for the one retry, if any.
    } finally {
      _loadingIcons = false;
    }
    _notify();
  }

  /// Takes pushed values. Does nothing when no state or online flag changes;
  /// otherwise replaces the list, so a poll already running drops its result,
  /// and leaves the banner alone.
  void applyLive(Map<int, ({ChannelState state, bool online})> values) {
    final current = _channels;
    if (current == null || _disposed) return;
    final fresh = const ApplyLiveValues()(current, values);
    var changed = false;
    for (var i = 0; i < current.length; i++) {
      if (current[i].state != fresh[i].state ||
          current[i].online != fresh[i].online) {
        changed = true;
        break;
      }
    }
    if (!changed) return;
    _channels = _pushed = fresh;
    // Only the channels the push carries hold fresh data.
    tracker.onRefresh([
      for (final c in fresh)
        if (values.containsKey(c.id)) c,
    ], startedAt: ++_generation);
    _notify();
  }

  Future<void> act(Channel channel, ChannelAction action) async {
    _actionErrors.remove(channel.id);
    try {
      switch (action) {
        case SetTemperature(:final celsius):
          await _setTemperature(channel.id, celsius);
        default:
          await _execute(channel.id, action);
      }
    } on ActionRejected catch (e) {
      _actionErrors[channel.id] = e.message;
      _notify();
      return;
    } on DomainError catch (e) {
      _handle(e);
      _notify();
      return;
    }
    tracker.start(channel.id, action, afterGeneration: _generation);
    _notify();
    await poll.refreshNow();
  }

  void _handle(DomainError e) {
    switch (e) {
      case Unauthorized():
        poll.onCovered();
        onUnauthorized(e.message);
      case NotReachable():
        _banner = cannotReachBanner;
      case ServerError():
        _banner = serverErrorBanner;
      case ActionRejected() ||
          Conflict() ||
          LiveRefused() ||
          LiveProtocolError():
        break; // Shown by the caller; the switch must be exhaustive.
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    poll.dispose();
    super.dispose();
  }
}
