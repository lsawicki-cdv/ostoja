import '../domain/entities/user_icon.dart';
import '../domain/repositories/user_icon_repository.dart';

class LoadUserIcons {
  const LoadUserIcons(this._icons);

  final UserIconRepository _icons;

  /// Icons of the distinct non-null [ids]; no request without any.
  Future<Map<int, UserIcon>> call(Iterable<int?> ids) {
    final wanted = {for (final id in ids) ?id};
    if (wanted.isEmpty) return Future.value(const {});
    return _icons.userIcons(wanted);
  }
}
