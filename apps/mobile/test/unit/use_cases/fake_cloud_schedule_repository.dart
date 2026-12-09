import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/domain/repositories/cloud_schedule_repository.dart';

class FakeCloudScheduleRepository implements CloudScheduleRepository {
  List<CloudSchedule> schedules = [];

  /// Thrown by every call when set.
  Object? error;

  /// What `schedule(id)` answers; defaults to the listed schedule.
  CloudSchedule? readBack;
  final calls = <String>[];

  @override
  Future<List<CloudSchedule>> listSchedules() async {
    calls.add('list');
    if (error != null) throw error!;
    return schedules;
  }

  @override
  Future<CloudSchedule> schedule(int id) async {
    calls.add('schedule $id');
    if (error != null) throw error!;
    return readBack ?? schedules.firstWhere((s) => s.id == id);
  }

  @override
  Future<void> enable(int id) async {
    calls.add('enable $id');
    if (error != null) throw error!;
  }

  @override
  Future<void> disable(int id) async {
    calls.add('disable $id');
    if (error != null) throw error!;
  }
}
