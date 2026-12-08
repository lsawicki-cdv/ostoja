import '../domain/entities/cloud_schedule.dart';
import '../domain/errors/errors.dart';
import '../domain/repositories/cloud_schedule_repository.dart';

class DisableCloudSchedule {
  const DisableCloudSchedule(this._schedules);

  final CloudScheduleRepository _schedules;

  /// Refuses a schedule that is already off, before any request.
  Future<void> call(CloudSchedule schedule) async {
    if (!schedule.enabled) {
      throw const ActionRejected('The schedule is already off.');
    }
    await _schedules.disable(schedule.id);
  }
}
