@Tags(['live'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/entry/adapters/supla_cloud_rest_client.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart';

// Plain test(), not testWidgets: the widget binding would answer HTTP with 400.
// Never print the token, host, captions or ids; failures show status/kind only.
void main() {
  final token = Platform.environment['OSTOJA_LIVE_TOKEN'];
  final safeId = int.tryParse(
    Platform.environment['OSTOJA_LIVE_SAFE_CHANNEL_ID'] ?? '',
  );

  late SuplaCloudRestClient client;
  late CloudAccount account;

  setUpAll(() {
    // --run-skipped ignores the tag skip, so require the token here.
    if (token == null || token.isEmpty) fail('OSTOJA_LIVE_TOKEN is not set');
    account = const DecodeCloudAccount()(token);
    client = SuplaCloudRestClient(account);
  });

  test('token-info grants the three required scopes', () async {
    final scopes = await client.verify(account);
    expect(requiredScopes.difference(scopes).isEmpty, isTrue);
  });

  test('channel list and states parse with the adapter', () async {
    final channels = await client.listChannels();
    expect(channels.isNotEmpty, isTrue);
    final states = await client.channelStates({
      for (final c in channels) c.id: c.function,
    });
    expect(states.isNotEmpty, isTrue);
  });

  test('STOP sent to the safe roller shutter is accepted', () async {
    if (safeId == null) {
      markTestSkipped('OSTOJA_LIVE_SAFE_CHANNEL_ID is not set');
      return;
    }
    final channels = await client.listChannels();
    final safe = channels.where((c) => c.id == safeId).toList();
    expect(safe.length, 1, reason: 'safe channel not found in the list');
    expect(
      safe.single.function == ChannelFunction.rollerShutter,
      isTrue,
      reason: 'safe channel is not a roller shutter; nothing was sent',
    );
    // execute completes only on a 2xx answer; the cloud answers STOP with 202.
    await client.execute(safeId, const Stop());
  });
}
