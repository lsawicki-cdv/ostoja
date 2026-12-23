import '../entities/access_id.dart';
import '../entities/account_details.dart';
import '../entities/client_app.dart';
import '../entities/cloud_notification.dart';
import '../entities/device.dart';
import '../entities/managed_location.dart';

/// Reads only: the management views change nothing.
abstract interface class ManagementRepository {
  Future<List<Device>> listDevices();
  Future<List<ManagedLocation>> listLocations();
  Future<List<ClientApp>> listClientApps();
  Future<List<AccessId>> listAccessIds();
  Future<List<CloudNotification>> listNotifications();
  Future<AccountDetails> accountDetails();
}
