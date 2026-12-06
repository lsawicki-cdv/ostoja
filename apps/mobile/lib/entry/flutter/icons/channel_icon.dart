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
  Widget build(BuildContext context) => UserIconImage(
    icon: userIcon,
    index: userIconImageIndex(channel, userIcon?.images.length ?? 0),
    fallback: Icon(builtInIcon(channel.function), size: size),
  );
}

/// Image [index] of a user icon, or [fallback] when there is none or it fails.
class UserIconImage extends StatelessWidget {
  const UserIconImage({
    super.key,
    required this.icon,
    required this.index,
    required this.fallback,
  });

  final UserIcon? icon;
  final int index;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final icon = this.icon;
    if (icon == null || icon.images.isEmpty) return fallback;
    final px = (ChannelIcon.size * MediaQuery.devicePixelRatioOf(context))
        .ceil();
    final image = Image(
      image: ResizeImage(
        MemoryImage(icon.images[index]),
        width: px,
        height: px,
        policy: ResizeImagePolicy.fit,
      ),
      width: ChannelIcon.size,
      height: ChannelIcon.size,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => fallback,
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
