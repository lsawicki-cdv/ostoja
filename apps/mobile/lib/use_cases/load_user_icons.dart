import '../domain/entities/channel.dart';
import '../domain/entities/user_icon.dart';
import '../domain/repositories/user_icon_repository.dart';

class LoadUserIcons {
  const LoadUserIcons(this._icons);

  final UserIconRepository _icons;

  /// Icons of the distinct `userIconId`s of [channels]; no request without any.
  Future<Map<int, UserIcon>> call(List<Channel> channels) {
    final ids = {
      for (final c in channels)
        if (c.userIconId != null) c.userIconId!,
    };
    if (ids.isEmpty) return Future.value(const {});
    return _icons.userIcons(ids);
  }
}
