import '../domain/entities/managed_location.dart';
import '../domain/repositories/management_repository.dart';
import 'sort_by_shown_name.dart';

class ListLocations {
  const ListLocations(this._management);

  final ManagementRepository _management;

  Future<List<ManagedLocation>> call() async => sortByShownName(
    await _management.listLocations(),
    (item) => item.shownName,
    (item) => item.id,
  );
}
