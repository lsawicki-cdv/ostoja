import '../domain/entities/channel_action.dart';
import '../domain/repositories/channel_repository.dart';

class SetThermostatTemperature {
  const SetThermostatTemperature(this._channels);

  final ChannelRepository _channels;

  Future<void> call(int channelId, double celsius) =>
      _channels.execute(channelId, SetTemperature(celsius));
}
