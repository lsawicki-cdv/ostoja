import '../domain/entities/access_id.dart';
import '../domain/repositories/management_repository.dart';
import 'sort_by_shown_name.dart';

class ListAccessIds {
  const ListAccessIds(this._management);

  final ManagementRepository _management;

  Future<List<AccessId>> call() async => sortByShownName(
    await _management.listAccessIds(),
    (item) => item.shownName,
    (item) => item.id,
  );
}
