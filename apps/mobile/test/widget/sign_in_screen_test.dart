import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/access_token_store.dart';
import 'package:ostoja_mobile/entry/flutter/error_banner.dart';
import 'package:ostoja_mobile/entry/flutter/sign_in/sign_in_controller.dart';
import 'package:ostoja_mobile/entry/flutter/sign_in/sign_in_screen.dart';
import 'package:ostoja_mobile/use_cases/decode_cloud_account.dart';
import 'package:ostoja_mobile/use_cases/save_access_token.dart';

import '../unit/use_cases/fake_password_sign_in.dart';

class FakeSave implements SaveAccessToken {
  final saved = <CloudAccount>[];
  Object? failure;
  Completer<void>? gate;

  @override
  Future<void> call(CloudAccount account) async {
    await gate?.future;
    if (failure != null) throw failure!;
    saved.add(account);
  }
}

class _Store implements AccessTokenStore {
  @override
  Future<CloudAccount?> load() async => null;
  @override
  Future<void> save(CloudAccount account) async {}
  @override
  Future<String> installId() async => 'a1b2c3d4';
  @override
  Future<void> clear() async {}
}

FakePasswordSignIn _fakeSignIn() => FakePasswordSignIn(
  session: WebappSession(baseUrl: Uri.parse('https://x.test'), token: 't'),
  token: 'unused',
);

final cloud = base64.encode(utf8.encode('https://cloud.example.test'));
final fakeToken = 'FAKE-TOKEN-NOT-REAL.$cloud';

void main() {
  late FakeSave save;
  late List<CloudAccount> signedIn;
  late List<MethodCall> clipboardCalls;
  late String? clipboardText;

  setUp(() {
    save = FakeSave();
    signedIn = [];
    clipboardCalls = [];
    clipboardText = fakeToken;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          clipboardCalls.add(call);
          if (call.method == 'Clipboard.getData') {
            return <String, dynamic>{'text': clipboardText};
          }
          if (call.method == 'Clipboard.setData') {
            clipboardText = (call.arguments as Map)['text'] as String?;
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pump(WidgetTester tester) async {
    final controller = SignInController(
      decodeCloudAccount: const DecodeCloudAccount(),
      saveAccessToken: save,
      store: _Store(),
      passwordSignInFactory: _fakeSignIn,
      onSignedIn: signedIn.add,
    );
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(home: SignInScreen(controller: controller)),
    );
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  testWidgets('the content sits in one card under the app name', (
    tester,
  ) async {
    await pump(tester);

    final card = find.byType(Card);
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: field('Access token')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: card, matching: find.text('Continue')),
      findsOneWidget,
    );
    expect(find.text('Ostoja'), findsOneWidget);
    expect(
      tester.getBottomLeft(find.text('Ostoja')).dy,
      lessThan(tester.getTopLeft(card).dy),
    );
  });

  testWidgets('the error banner uses the error container colours', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(colorScheme: const ColorScheme.light()),
        home: const Scaffold(body: ErrorBanner(message: 'Oops')),
      ),
    );

    final scheme = const ColorScheme.light();
    final banner = tester.widget<MaterialBanner>(find.byType(MaterialBanner));
    expect(banner.backgroundColor, scheme.errorContainer);
    expect(banner.contentTextStyle?.color, scheme.onErrorContainer);
  });

  testWidgets(
    'paste button fills the obscured field and clears the clipboard',
    (tester) async {
      await pump(tester);
      await tester.tap(find.text('Paste token'));
      await tester.pumpAndSettle();

      final tokenField = tester.widget<TextField>(field('Access token'));
      expect(tokenField.obscureText, isTrue);
      expect(tokenField.controller!.text, fakeToken);
      expect(
        clipboardCalls.map((c) => c.method),
        contains('Clipboard.getData'),
      );
      final clear = clipboardCalls.lastWhere(
        (c) => c.method == 'Clipboard.setData',
      );
      expect((clear.arguments as Map)['text'], '');
      expect(clipboardText, '');
    },
  );

  testWidgets('typing into the field does not touch the clipboard', (
    tester,
  ) async {
    await pump(tester);
    await tester.enterText(field('Access token'), fakeToken);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(
      clipboardCalls.map((c) => c.method),
      isNot(
        anyOf(contains('Clipboard.getData'), contains('Clipboard.setData')),
      ),
    );
    expect(find.text('https://cloud.example.test'), findsOneWidget);
  });

  testWidgets('shows the decoded host and verifies only after confirming', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Paste token'));
    await tester.pumpAndSettle();

    expect(find.text('Sign in to cloud.example.test?'), findsOneWidget);
    expect(find.text('https://cloud.example.test'), findsOneWidget);
    expect(find.text('Confirm and sign in'), findsOneWidget);
    expect(save.saved, isEmpty);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && (w.data ?? '').contains('FAKE-TOKEN'),
      ),
      findsNothing,
    );

    await tester.tap(find.text('Confirm and sign in'));
    await tester.pumpAndSettle();

    expect(save.saved.single.baseUrl, Uri.parse('https://cloud.example.test'));
    expect(signedIn, save.saved);
  });

  testWidgets('trims the pasted token before decoding', (tester) async {
    clipboardText = '  $fakeToken\n';
    await pump(tester);
    await tester.tap(find.text('Paste token'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and sign in'));
    await tester.pumpAndSettle();

    expect(save.saved.single.token, fakeToken);
  });

  testWidgets('asks for the cloud URL when the token does not decode', (
    tester,
  ) async {
    await pump(tester);
    expect(field('Cloud URL'), findsNothing);

    await tester.enterText(field('Access token'), 'FAKE-TOKEN-NO-SUFFIX');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(field('Cloud URL'), findsOneWidget);
    expect(find.text('Confirm and sign in'), findsNothing);

    await tester.enterText(field('Cloud URL'), ' https://my.example.test ');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('https://my.example.test'), findsOneWidget);
    await tester.tap(find.text('Confirm and sign in'));
    await tester.pumpAndSettle();
    expect(save.saved.single.baseUrl, Uri.parse('https://my.example.test'));
  });

  testWidgets('hints at the four scopes', (tester) async {
    await pump(tester);
    expect(
      find.text(
        'Make a token with Channels: Read, Modification, Action execution '
        'and Locations: Read',
      ),
      findsOneWidget,
    );
  });

  testWidgets('names the missing scopes', (tester) async {
    save.failure = const MissingScopes({'locations_r', 'channels_ea'});
    await pump(tester);
    await tester.tap(find.text('Paste token'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and sign in'));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'The token lacks required scopes: channels_ea, locations_r. '
        'Make a new token in Supla Cloud and sign in with it.',
      ),
      findsOneWidget,
    );
    expect(signedIn, isEmpty);
  });

  testWidgets('shows the reason for Unauthorized', (tester) async {
    save.failure = const Unauthorized('token revoked');
    await pump(tester);
    await tester.tap(find.text('Paste token'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and sign in'));
    await tester.pumpAndSettle();

    expect(find.text('token revoked'), findsOneWidget);
    expect(signedIn, isEmpty);
  });

  testWidgets('rejects an http URL', (tester) async {
    await pump(tester);
    await tester.enterText(field('Access token'), 'FAKE-TOKEN-NO-SUFFIX');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(field('Cloud URL'), 'http://plain.example.test');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.textContaining('https://'), findsWidgets);
    expect(find.text('Confirm and sign in'), findsNothing);
  });

  testWidgets('explains how to revoke a token', (tester) async {
    await pump(tester);
    expect(
      find.textContaining('Security → Personal access tokens'),
      findsOneWidget,
    );
  });

  testWidgets('shows the message for NotReachable', (tester) async {
    save.failure = const NotReachable('offline right now');
    await pump(tester);
    await tester.tap(find.text('Paste token'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and sign in'));
    await tester.pumpAndSettle();

    expect(find.textContaining('offline right now'), findsOneWidget);
    expect(signedIn, isEmpty);
  });

  testWidgets('recovers from an unexpected error without leaking it', (
    tester,
  ) async {
    save.failure = FormatException('boom $fakeToken');
    await pump(tester);
    await tester.tap(find.text('Paste token'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm and sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Could not sign in'), findsOneWidget);
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && (w.data ?? '').contains('FAKE-TOKEN'),
      ),
      findsNothing,
    );
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(button.onPressed, isNotNull);
    expect(signedIn, isEmpty);
  });

  testWidgets('a second confirm while one is in flight is ignored', (
    tester,
  ) async {
    save.gate = Completer<void>();
    final controller = SignInController(
      decodeCloudAccount: const DecodeCloudAccount(),
      saveAccessToken: save,
      store: _Store(),
      passwordSignInFactory: _fakeSignIn,
      onSignedIn: signedIn.add,
    );
    addTearDown(controller.dispose);
    controller
      ..setToken(fakeToken)
      ..decode();

    final first = controller.confirm();
    final second = controller.confirm();
    save.gate!.complete();
    await Future.wait([first, second]);

    expect(save.saved, hasLength(1));
    expect(signedIn, hasLength(1));
  });

  testWidgets('refuses a decoded address that carries userinfo', (
    tester,
  ) async {
    clipboardText =
        'FAKE-TOKEN-NOT-REAL.'
        '${base64.encode(utf8.encode('https://cloud.example@evil.example'))}';
    await pump(tester);
    await tester.tap(find.text('Paste token'));
    await tester.pumpAndSettle();

    expect(find.text('Confirm and sign in'), findsNothing);
    expect(find.textContaining('looks suspicious'), findsOneWidget);
    expect(save.saved, isEmpty);
  });

  testWidgets('Continue with an empty token shows an error and no request', (
    tester,
  ) async {
    await pump(tester);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(find.text('Paste your access token first.'), findsOneWidget);
    expect(field('Cloud URL'), findsNothing);
    expect(find.text('Confirm and sign in'), findsNothing);
    expect(save.saved, isEmpty);
  });
}
