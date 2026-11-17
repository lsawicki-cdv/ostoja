import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';

class FakeChannelRepository implements ChannelRepository {
  List<Channel> channels = [];
  Map<int, ({ChannelState state, bool online})> states = {};
  Map<int, ChannelFunction>? lastFunctions;
  Object? error;
  final executed = <(int, ChannelAction)>[];

  @override
  Future<List<Channel>> listChannels() async {
    if (error != null) throw error!;
    return channels;
  }

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  ) async {
    lastFunctions = functions;
    if (error != null) throw error!;
    return states;
  }

  @override
  Future<void> execute(int channelId, ChannelAction action) async {
    if (error != null) throw error!;
    executed.add((channelId, action));
  }
}
