import '../domain/entities/channel.dart';
import '../domain/repositories/channel_repository.dart';

class ListChannels {
  const ListChannels(this._channels);

  final ChannelRepository _channels;

  Future<List<Channel>> call() => _channels.listChannels();
}
