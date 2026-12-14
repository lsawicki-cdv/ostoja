import 'channel_function.dart';

const _covered = {
  ChannelFunction.powerSwitch,
  ChannelFunction.lightSwitch,
  ChannelFunction.staircaseTimer,
  ChannelFunction.rollerShutter,
  ChannelFunction.rollerGarageDoor,
  ChannelFunction.thermometer,
  ChannelFunction.humidity,
  ChannelFunction.humidityAndTemperature,
  ChannelFunction.dimmer,
};

/// Whether live values replace REST values for this function (design 5.4).
bool isLiveCovered(ChannelFunction function) => _covered.contains(function);
