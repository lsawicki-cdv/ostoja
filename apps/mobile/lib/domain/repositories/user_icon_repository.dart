import '../entities/user_icon.dart';

abstract interface class UserIconRepository {
  /// Icons for [ids]; an icon that is invalid or unknown is absent.
  Future<Map<int, UserIcon>> userIcons(Set<int> ids);
}
