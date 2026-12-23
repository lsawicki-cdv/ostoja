import '../domain/entities/account_details.dart';
import '../domain/repositories/management_repository.dart';

class ReadAccountDetails {
  const ReadAccountDetails(this._management);

  final ManagementRepository _management;

  Future<AccountDetails> call() => _management.accountDetails();
}
