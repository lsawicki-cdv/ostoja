import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/weekly_schedule.dart';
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

  final renamed = <(int, String)>[];
  final savedSchedules = <(int, WeeklySchedule)>[];

  @override
  Future<void> rename(int channelId, String caption) async {
    if (error != null) throw error!;
    renamed.add((channelId, caption));
  }

  @override
  Future<void> saveSchedule(int channelId, WeeklySchedule schedule) async {
    if (error != null) throw error!;
    savedSchedules.add((channelId, schedule));
  }

  @override
  Future<void> execute(int channelId, ChannelAction action) async {
    if (error != null) throw error!;
    executed.add((channelId, action));
  }
}
