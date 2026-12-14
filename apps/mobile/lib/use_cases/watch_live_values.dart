import '../domain/entities/channel_function.dart';
import '../domain/entities/cloud_account.dart';
import '../domain/entities/live_event.dart';
import '../domain/repositories/access_token_store.dart';
import '../domain/repositories/live_channel_source.dart';
import '../domain/repositories/live_identity_store.dart';

/// Streams live values for the account, or nothing when this install has no
/// identity for the account's host.
class WatchLiveValues {
  const WatchLiveValues(this._store, this._source, this._tokens);

  final LiveIdentityStore _store;
  final LiveChannelSource _source;
  final AccessTokenStore _tokens;

  Stream<LiveEvent> call(
    CloudAccount account,
    Map<int, ChannelFunction> functions,
  ) async* {
    final identity = await _store.loadIdentity();
    if (identity == null) return;
    if (identity.host.toLowerCase() != account.baseUrl.host.toLowerCase()) {
      // A stale identity is never sent to another host.
      await _store.clearIdentity();
      return;
    }
    yield* _source.watch(
      identity,
      'Ostoja · ${await _tokens.installId()}',
      functions,
    );
  }
}
