import '../domain/entities/cloud_notification.dart';
import '../domain/repositories/management_repository.dart';
import 'sort_by_shown_name.dart';

class ListNotifications {
  const ListNotifications(this._management);

  final ManagementRepository _management;

  Future<List<CloudNotification>> call() async => sortByShownName(
    await _management.listNotifications(),
    (item) => item.shownName,
    (item) => item.id,
  );
}
