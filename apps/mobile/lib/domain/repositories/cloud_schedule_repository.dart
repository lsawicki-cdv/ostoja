import '../entities/cloud_schedule.dart';

abstract interface class CloudScheduleRepository {
  Future<List<CloudSchedule>> listSchedules();
  Future<CloudSchedule> schedule(int id);
  Future<void> enable(int id);

  /// Turns the schedule off and changes nothing else.
  Future<void> disable(int id);
}
