import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/user_icon.dart';
import '../../../domain/errors/errors.dart';
import '../../../use_cases/execute_channel_action.dart';
import '../../../use_cases/list_channels.dart';
import '../../../use_cases/load_user_icons.dart';
import '../../../use_cases/prune_history.dart';
import '../../../use_cases/refresh_channel_states.dart';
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
  bool _pruned = false;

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
    try {
      final current = _channels;
      _channels = current == null
          ? await _list()
          : await _refreshStates(current);
      _banner = null;
      tracker.onRefresh(_channels!, startedAt: generation);
    } on DomainError catch (e) {
      _handle(e);
      rethrow;
    } finally {
      _notify();
    }
    unawaited(_loadIconsOnce());
    unawaited(_pruneOnce());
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
      _icons = await _loadIcons(_channels!);
      _iconRounds = 0;
    } on Object {
      // Left for the one retry, if any.
    } finally {
      _loadingIcons = false;
    }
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
      case ActionRejected() || Conflict():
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
