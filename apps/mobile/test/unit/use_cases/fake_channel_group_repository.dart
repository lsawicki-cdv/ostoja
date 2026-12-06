import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/repositories/channel_group_repository.dart';

class FakeChannelGroupRepository implements ChannelGroupRepository {
  List<ChannelGroup> groups = [];
  Object? error;
  final executed = <(int, ChannelAction)>[];

  @override
  Future<List<ChannelGroup>> listGroups() async {
    if (error != null) throw error!;
    return groups;
  }

  @override
  Future<void> execute(int groupId, ChannelAction action) async {
    if (error != null) throw error!;
    executed.add((groupId, action));
  }
}
