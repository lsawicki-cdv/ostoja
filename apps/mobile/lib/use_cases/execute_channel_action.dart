import '../domain/entities/channel_action.dart';
import '../domain/repositories/channel_repository.dart';

class ExecuteChannelAction {
  const ExecuteChannelAction(this._channels);

  final ChannelRepository _channels;

  Future<void> call(int channelId, ChannelAction action) =>
      _channels.execute(channelId, action);
}
