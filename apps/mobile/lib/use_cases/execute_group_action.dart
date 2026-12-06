import '../domain/entities/channel_action.dart';
import '../domain/entities/channel_group.dart';
import '../domain/errors/errors.dart';
import '../domain/repositories/channel_group_repository.dart';

class ExecuteGroupAction {
  const ExecuteGroupAction(this._groups);

  final ChannelGroupRepository _groups;

  /// Refuses a kind the group does not offer, before any request.
  Future<void> call(ChannelGroup group, ChannelAction action) async {
    if (!group.offers(action.kind)) {
      throw const ActionRejected('The group does not offer this action');
    }
    await _groups.execute(group.id, action);
  }
}
