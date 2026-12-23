import '../domain/entities/device.dart';
import '../domain/repositories/management_repository.dart';
import 'sort_by_shown_name.dart';

class ListDevices {
  const ListDevices(this._management);

  final ManagementRepository _management;

  Future<List<Device>> call() async => sortByShownName(
    await _management.listDevices(),
    (item) => item.shownName,
    (item) => item.id,
  );
}
