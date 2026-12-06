import '../entities/channel_action.dart';
import '../entities/channel_group.dart';

abstract interface class ChannelGroupRepository {
  Future<List<ChannelGroup>> listGroups();
  Future<void> execute(int groupId, ChannelAction action);
}
