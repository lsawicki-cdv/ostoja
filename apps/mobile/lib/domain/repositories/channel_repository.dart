import '../entities/channel.dart';
import '../entities/channel_action.dart';
import '../entities/channel_function.dart';
import '../entities/channel_state.dart';
import '../entities/weekly_schedule.dart';

abstract interface class ChannelRepository {
  Future<List<Channel>> listChannels();
  Future<Map<int, ({ChannelState state, bool online})>> channelStates(
    Map<int, ChannelFunction> functions,
  );
  Future<void> execute(int channelId, ChannelAction action);
  Future<void> rename(int channelId, String caption);
  Future<void> saveSchedule(int channelId, WeeklySchedule schedule);
}
