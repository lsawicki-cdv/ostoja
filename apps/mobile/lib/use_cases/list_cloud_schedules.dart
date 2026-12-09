import '../domain/entities/cloud_schedule.dart';
import '../domain/repositories/cloud_schedule_repository.dart';

class ListCloudSchedules {
  const ListCloudSchedules(this._schedules);

  final CloudScheduleRepository _schedules;

  Future<List<CloudSchedule>> call() => _schedules.listSchedules();
}
