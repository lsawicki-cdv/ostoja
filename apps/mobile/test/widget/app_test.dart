import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/domain/repositories/channel_repository.dart';
import 'package:ostoja_mobile/domain/repositories/cloud_account_verifier.dart';
import 'package:ostoja_mobile/entry/config/app.dart';

class MemoryStore implements AccessTokenStore {
  CloudAccount? account;
  bool loadFails = false;
  bool clearFails = false;
  int clears = 0;

  @override
  Future<CloudAccount?> load() async {
    if (loadFails) throw const FormatException('secret-token-text');
    return account;
  }

  @override
  Future<void> save(CloudAccount a) async => account = a;

  @override
  Future<void> clear() async {
    clears++;
    if (clearFails) throw StateError('secret-token-text');
    account = null;
  }
}

class FakeClient implements ChannelRepository, CloudAccountVerifier {
  Object? listFailure;

  @override
  Future<Set<String>> verify(CloudAccount account) async => {
    'channels_r',
    'channels_ea',
    'locations_r',
  };

  @override
  Future<List<Channel>> listChannels() async {
    if (listFailure != null) throw listFailure!;
    return const [
      Channel(
        id: 1,
        caption: 'Lamp',
        location: Location(id: 1, caption: 'Home'),
        function: ChannelFunction.lightSwitch,
        state: ChannelState(on: false),
        online: true,
      ),
    ];
  }

  @override
  Future<Map<int, ({ChannelState state, bool online})>> channelStates() async =>
      {1: (state: const ChannelState(on: false), online: true)};

  @override
  Future<void> execute(int channelId, ChannelAction action) async {}
}

final cloud = base64.encode(utf8.encode('https://cloud.example.test'));
final account = CloudAccount(
  baseUrl: Uri.parse('https://cloud.example.test'),
  token: 'FAKE-TOKEN-NOT-REAL.$cloud',
);

void main() {
  late MemoryStore store;
  late FakeClient client;
  late List<CloudAccount> created;
  late List<CloudAccount> closed;

  setUp(() {
    store = MemoryStore();
    client = FakeClient();
    created = [];
    closed = [];
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      OstojaApp(
        store: store,
        clientFactory: (a) {
          created.add(a);
          return (
            repository: client,
            verifier: client,
            close: () => closed.add(a),
          );
        },
      ),
    );
    await tester.pumpAndSettle();
  }

  // Disposes before the test ends: pending poll timers fail the test otherwise.
  void appTest(String name, Future<void> Function(WidgetTester t) body) {
    testWidgets(name, (tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
    });
  }

  Future<void> signIn(WidgetTester tester) async {
    await tester.enterText(
      find.widgetWithText(TextField, 'Access token'),
      account.token,
    );
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and sign in'));
    await tester.pumpAndSettle();
  }

  appTest('empty store opens sign-in', (tester) async {
    await pump(tester);
    expect(find.text('Confirm and sign in'), findsNothing);
    expect(find.widgetWithText(TextField, 'Access token'), findsOneWidget);
    expect(created, isEmpty);
  });

  appTest('stored account opens the channel list', (tester) async {
    store.account = account;
    await pump(tester);
    expect(find.text('Lamp'), findsOneWidget);
    expect(created, [account]);
  });

  appTest('signing in creates a repository for that account', (tester) async {
    await pump(tester);
    await signIn(tester);
    expect(find.text('Lamp'), findsOneWidget);
    expect(store.account, account);
    expect(created, [account]);
    expect(closed, isEmpty);
  });

  appTest('sign-out returns to sign-in and clears the store', (tester) async {
    store.account = account;
    await pump(tester);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Access token'), findsOneWidget);
    expect(find.text('Lamp'), findsNothing);
    expect(store.account, isNull);
    expect(closed, [account]);
  });

  appTest('unauthorized replaces the stack with sign-in', (tester) async {
    store.account = account;
    client.listFailure = const Unauthorized('token revoked');
    await pump(tester);
    expect(find.widgetWithText(TextField, 'Access token'), findsOneWidget);
    expect(find.textContaining('token revoked'), findsOneWidget);
    expect(store.account, isNull);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    expect(nav.canPop(), isFalse);
  });

  appTest('unreadable store opens sign-in with a fixed reason', (tester) async {
    store.loadFails = true;
    await pump(tester);
    expect(find.widgetWithText(TextField, 'Access token'), findsOneWidget);
    expect(
      find.text('Could not read the saved sign-in. Sign in again.'),
      findsOneWidget,
    );
    expect(find.textContaining('secret-token-text'), findsNothing);
    expect(store.clears, 1);
  });

  appTest('unreadable store still opens sign-in when clear fails', (
    tester,
  ) async {
    store.loadFails = true;
    store.clearFails = true;
    await pump(tester);
    expect(find.widgetWithText(TextField, 'Access token'), findsOneWidget);
  });

  appTest('sign-out lands on sign-in even when clearing fails', (tester) async {
    store.account = account;
    store.clearFails = true;
    await pump(tester);
    await tester.tap(find.byTooltip('Sign out'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Access token'), findsOneWidget);
    expect(find.text('Lamp'), findsNothing);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    expect(nav.canPop(), isFalse);
  });

  appTest('unauthorized lands on sign-in even when clearing fails', (
    tester,
  ) async {
    store.account = account;
    store.clearFails = true;
    client.listFailure = const Unauthorized('token revoked');
    await pump(tester);
    expect(find.widgetWithText(TextField, 'Access token'), findsOneWidget);
    expect(find.textContaining('token revoked'), findsOneWidget);
    final nav = tester.state<NavigatorState>(find.byType(Navigator));
    expect(nav.canPop(), isFalse);
  });

  appTest('registers the RouteObserver', (tester) async {
    await pump(tester);
    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.navigatorObservers!.whereType<RouteObserver>(), hasLength(1));
  });
}
