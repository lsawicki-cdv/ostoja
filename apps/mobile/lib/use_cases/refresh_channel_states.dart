import '../domain/entities/channel.dart';
import '../domain/repositories/channel_repository.dart';

class RefreshChannelStates {
  const RefreshChannelStates(this._channels);

  final ChannelRepository _channels;

  /// Returns [channels] with state and online flag taken from the cloud.
  /// Channels without a reported state stay as they are; states for ids not
  /// in [channels] are ignored.
  Future<List<Channel>> call(List<Channel> channels) async {
    final states = await _channels.channelStates({
      for (final c in channels) c.id: c.function,
    });
    return [
      for (final c in channels)
        if (states[c.id] case final s?)
          Channel(
            id: c.id,
            caption: c.caption,
            location: c.location,
            function: c.function,
            state: s.state,
            online: s.online,
            actions: c.actions,
            temperatureRange: c.temperatureRange,
            schedule: c.schedule,
            heatCoolOffset: c.heatCoolOffset,
            userIconId: c.userIconId,
          )
        else
          c,
    ];
  }
}
