import 'package:flutter/foundation.dart';

import '../../../domain/entities/cloud_schedule.dart';
import '../../../domain/errors/errors.dart';
import '../../../use_cases/disable_cloud_schedule.dart';
import '../../../use_cases/enable_cloud_schedule.dart';
import '../../../use_cases/list_cloud_schedules.dart';
import '../channel_texts.dart';
import '../poll_controller.dart';

/// State of the schedule list: every poll loads the whole list. The caller
/// owns it and must dispose it, which disposes the poll.
class CloudScheduleListController extends ChangeNotifier {
  CloudScheduleListController({
    required ListCloudSchedules listCloudSchedules,
    required EnableCloudSchedule enableCloudSchedule,
    required DisableCloudSchedule disableCloudSchedule,
    required this.onUnauthorized,
  }) : _list = listCloudSchedules,
       _enable = enableCloudSchedule,
       _disable = disableCloudSchedule {
    poll = PollController(_refresh, shown: false);
  }

  final ListCloudSchedules _list;
  final EnableCloudSchedule _enable;
  final DisableCloudSchedule _disable;

  /// Called with the reason when the cloud rejects the token.
  final void Function(String reason) onUnauthorized;

  late final PollController poll;

  List<CloudSchedule>? _schedules;
  String? _banner;
  final _actionErrors = <int, String>{};
  final _busy = <int>{};
  bool _disposed = false;

  /// Null until the first load succeeds.
  List<CloudSchedule>? get schedules => _schedules;

  /// Banner text for a failed refresh; null when none.
  String? get banner => _banner;

  /// The message of the last rejected change on [id], if any.
  String? actionError(int id) => _actionErrors[id];

  /// True while a change on [id] runs.
  bool busy(int id) => _busy.contains(id);

  Future<void> _refresh() async {
    try {
      _schedules = await _list();
      _banner = null;
    } on DomainError catch (e) {
      _handle(e);
      _notify();
      rethrow;
    }
    _notify();
  }

  Future<void> enable(CloudSchedule schedule) =>
      _act(schedule, () => _enable(schedule));

  Future<void> disable(CloudSchedule schedule) =>
      _act(schedule, () => _disable(schedule));

  Future<void> _act(
    CloudSchedule schedule,
    Future<void> Function() action,
  ) async {
    _actionErrors.remove(schedule.id);
    _busy.add(schedule.id);
    _notify();
    try {
      await action();
    } on ActionRejected catch (e) {
      _actionErrors[schedule.id] = e.message;
      return;
    } on DomainError catch (e) {
      _handle(e);
      return;
    } finally {
      _busy.remove(schedule.id);
      _notify();
    }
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
