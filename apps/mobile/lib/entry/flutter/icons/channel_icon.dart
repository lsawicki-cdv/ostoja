import 'package:flutter/material.dart';

import '../../../domain/entities/channel.dart';
import '../../../domain/entities/channel_function.dart';
import '../../../domain/entities/channel_state.dart';
import '../../../domain/entities/user_icon.dart';
import '../channel_texts.dart';
import '../ui/theme.dart';

/// Which image of a user icon shows for the channel's state.
int userIconImageIndex(Channel channel, int imageCount) {
  final state = channel.state;
  final index = switch (state) {
    SwitchState(:final on) => on == true ? 1 : 0,
    LightState(:final on) => on == true ? 1 : 0,
    BinaryState(:final hi) => hi == true ? 1 : 0,
    ShutterState(:final shutPercent) => shutPercent == 100 ? 1 : 0,
    ValveState(:final closed) => closed == true ? 1 : 0,
    TankState(:final fillLevel) => switch (fillLevel) {
      null || 0 => 0,
      100 => 2,
      _ => 1,
    },
    ClimateState()
        when channel.function == ChannelFunction.humidityAndTemperature =>
      1,
    _ => 0,
  };
  return index < imageCount ? index : 0;
}

/// The user's icon of the channel, else the built-in icon of its function.
class ChannelIcon extends StatelessWidget {
  const ChannelIcon({super.key, required this.channel, this.userIcon});

  static const size = 40.0;

  final Channel channel;
  final UserIcon? userIcon;

  @override
  Widget build(BuildContext context) {
    final builtIn = Icon(builtInIcon(channel.function), size: size);
    final icon = userIcon;
    if (icon == null || icon.images.isEmpty) return builtIn;
    final bytes = icon.images[userIconImageIndex(channel, icon.images.length)];
    final px = (size * MediaQuery.devicePixelRatioOf(context)).ceil();
    final image = Image(
      image: ResizeImage(
        MemoryImage(bytes),
        width: px,
        height: px,
        policy: ResizeImagePolicy.fit,
      ),
      width: size,
      height: size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => builtIn,
    );
    if (Theme.brightnessOf(context) != Brightness.dark) return image;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: iconBackdrop(),
        borderRadius: BorderRadius.circular(8),
      ),
      child: image,
    );
  }
}
