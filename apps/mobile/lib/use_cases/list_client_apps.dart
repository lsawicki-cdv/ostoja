import '../domain/entities/client_app.dart';
import '../domain/repositories/management_repository.dart';
import 'sort_by_shown_name.dart';

class ListClientApps {
  const ListClientApps(this._management);

  final ManagementRepository _management;

  Future<List<ClientApp>> call() async => sortByShownName(
    await _management.listClientApps(),
    (item) => item.shownName,
    (item) => item.id,
  );
}
