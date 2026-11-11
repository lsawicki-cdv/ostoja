import 'channel_function.dart';
import 'channel_state.dart';
import 'location.dart';

class Channel {
  const Channel({
    required this.id,
    required this.caption,
    required this.location,
    required this.function,
    required this.state,
    required this.online,
    this.temperatureRange,
  });

  final int id;
  final String caption;
  final Location location;
  final ChannelFunction function;
  final ChannelState state;
  final bool online;
  final ({double min, double max})? temperatureRange;

  Channel copyWith({ChannelState? state, bool? online}) => Channel(
    id: id,
    caption: caption,
    location: location,
    function: function,
    state: state ?? this.state,
    online: online ?? this.online,
    temperatureRange: temperatureRange,
  );
}
