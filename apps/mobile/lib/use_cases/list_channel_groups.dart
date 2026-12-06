import '../domain/entities/channel_group.dart';
import '../domain/repositories/channel_group_repository.dart';

class ListChannelGroups {
  const ListChannelGroups(this._groups);

  final ChannelGroupRepository _groups;

  Future<List<ChannelGroup>> call() => _groups.listGroups();
}
