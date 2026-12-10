import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../domain/entities/channel_action.dart';
import '../../../domain/entities/channel_group.dart';
import '../../../domain/entities/user_icon.dart';
import '../../../domain/errors/errors.dart';
import '../../../use_cases/execute_group_action.dart';
import '../../../use_cases/list_channel_groups.dart';
import '../../../use_cases/load_user_icons.dart';
import '../channel_texts.dart';
import '../pending_tracker.dart';
import '../poll_controller.dart';

/// State of the group list: every poll loads the whole list. The caller owns
/// it and must dispose it, which disposes the poll. [tracker] is the groups
/// tab's own, so group ids never meet channel ids.
class GroupListController extends ChangeNotifier {
  GroupListController({
    required ListChannelGroups listGroups,
    required ExecuteGroupAction executeAction,
    required LoadUserIcons loadUserIcons,
    required this.tracker,
    required this.onUnauthorized,
  }) : _list = listGroups,
       _execute = executeAction,
       _loadIcons = loadUserIcons {
    poll = PollController(_refresh, shown: false);
  }

  final ListChannelGroups _list;
  final ExecuteGroupAction _execute;
  final LoadUserIcons _loadIcons;
  final PendingTracker tracker;

  /// Called with the reason when the cloud rejects the token.
  final void Function(String reason) onUnauthorized;

  late final PollController poll;

  List<ChannelGroup>? _groups;
  String? _banner;
  final _actionErrors = <int, String>{};
  bool _disposed = false;
  Map<int, UserIcon> _icons = const {};
  // Icon rounds still allowed: the first load and one retry after the next
  // successful poll.
  int _iconRounds = 2;
  bool _loadingIcons = false;
  int _generation = 0;

  /// Null until the first load succeeds.
  List<ChannelGroup>? get groups => _groups;

  Map<int, UserIcon> get icons => Map.unmodifiable(_icons);

  /// Banner text for a failed refresh; null when none.
  String? get banner => _banner;

  /// The message of the last rejected action on [groupId], if any.
  String? actionError(int groupId) => _actionErrors[groupId];

  Future<void> _refresh() async {
    final generation = ++_generation;
    try {
      final fresh = await _list();
      _groups = fresh;
      _banner = null;
      tracker.onGroupRefresh(fresh, startedAt: generation);
    } on DomainError catch (e) {
      _handle(e);
      _notify();
      rethrow;
    }
    _notify();
    unawaited(_loadIconsOnce());
  }

  /// Not awaited; errors are never shown, cards keep their built-in icons.
  Future<void> _loadIconsOnce() async {
    if (_iconRounds == 0 || _loadingIcons || _disposed) return;
    _loadingIcons = true;
    _iconRounds--;
    try {
      _icons = await _loadIcons(_groups!.map((g) => g.userIconId));
      _iconRounds = 0;
    } on Object {
      // Left for the one retry, if any.
    } finally {
      _loadingIcons = false;
    }
    _notify();
  }

  Future<void> act(ChannelGroup group, ChannelAction action) async {
    _actionErrors.remove(group.id);
    try {
      await _execute(group, action);
    } on ActionRejected catch (e) {
      _actionErrors[group.id] = e.message;
      _notify();
      return;
    } on DomainError catch (e) {
      _handle(e);
      _notify();
      return;
    }
    tracker.start(group.id, action, afterGeneration: _generation);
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
