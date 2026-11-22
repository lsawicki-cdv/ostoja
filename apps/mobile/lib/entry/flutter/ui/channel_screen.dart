import 'package:flutter/widgets.dart';

import '../../../domain/entities/channel.dart';
import '../channels/channel_list_controller.dart';

/// Shared by the screens opened from the channel list: finds the screen's
/// channel and keeps polling while the screen is on top.
mixin ChannelScreenState<T extends StatefulWidget> on State<T> {
  ChannelListController get list;
  int get channelId;

  Channel? get channel {
    for (final c in list.channels ?? const <Channel>[]) {
      if (c.id == channelId) return c;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    // The list route is covered by now; keep states fresh while this is shown.
    // The list's didPopNext resumes polling when this screen is popped.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) list.poll.onTopRoute();
    });
  }
}
