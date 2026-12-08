import '../domain/entities/cloud_schedule.dart';
import '../domain/errors/errors.dart';
import '../domain/repositories/cloud_schedule_repository.dart';

class EnableCloudSchedule {
  const EnableCloudSchedule(this._schedules);

  final CloudScheduleRepository _schedules;

  /// Turns the schedule on, then reads it back: the cloud turns off one with
  /// no future run.
  Future<void> call(CloudSchedule schedule) async {
    if (schedule.enabled) {
      throw const ActionRejected('The schedule is already on.');
    }
    await _schedules.enable(schedule.id);
    final after = await _schedules.schedule(schedule.id);
    if (!after.enabled) {
      throw const ActionRejected(
        'The cloud left it off: it has no future run.',
      );
    }
  }
}
