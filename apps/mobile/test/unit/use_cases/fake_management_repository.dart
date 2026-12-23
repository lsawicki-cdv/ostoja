import 'package:ostoja_mobile/domain/entities/access_id.dart';
import 'package:ostoja_mobile/domain/entities/account_details.dart';
import 'package:ostoja_mobile/domain/entities/client_app.dart';
import 'package:ostoja_mobile/domain/entities/cloud_notification.dart';
import 'package:ostoja_mobile/domain/entities/device.dart';
import 'package:ostoja_mobile/domain/entities/managed_location.dart';
import 'package:ostoja_mobile/domain/repositories/management_repository.dart';

class FakeManagementRepository implements ManagementRepository {
  List<Device> devices = [];
  List<ManagedLocation> locations = [];
  List<ClientApp> clientApps = [];
  List<AccessId> accessIds = [];
  List<CloudNotification> notifications = [];
  AccountDetails account = const AccountDetails();

  /// Thrown by every call while set.
  Object? error;
  int calls = 0;

  Future<T> _answer<T>(T value) async {
    calls++;
    if (error != null) throw error!;
    return value;
  }

  @override
  Future<List<Device>> listDevices() => _answer(devices);

  @override
  Future<List<ManagedLocation>> listLocations() => _answer(locations);

  @override
  Future<List<ClientApp>> listClientApps() => _answer(clientApps);

  @override
  Future<List<AccessId>> listAccessIds() => _answer(accessIds);

  @override
  Future<List<CloudNotification>> listNotifications() => _answer(notifications);

  @override
  Future<AccountDetails> accountDetails() => _answer(account);
}
