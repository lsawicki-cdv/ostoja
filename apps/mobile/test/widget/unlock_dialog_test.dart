import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/domain/repositories/password_sign_in.dart';
import 'package:ostoja_mobile/entry/flutter/management/management_lock.dart';
import 'package:ostoja_mobile/entry/flutter/management/unlock_dialog.dart';

import '../unit/use_cases/fake_password_sign_in.dart';

final _url = Uri.parse('https://svr1.supla.org');

class _Client extends FakePasswordSignIn {
  _Client()
    : super(
        session: WebappSession(
          baseUrl: _url,
          token: 'webapp',
          expiresIn: const Duration(seconds: 1200),
        ),
        token: 'unused',
      );

  /// Holds back [signIn] while set.
  Future<void>? gate;
  final sent = <(String, String)>[];

  @override
  Future<WebappSession> signIn(
    Uri server,
    String email,
    String password,
  ) async {
    sent.add((email, password));
    await gate;
    return super.signIn(server, email, password);
  }
}

void main() {
  late _Client client;
  late ManagementLock lock;
  late GlobalKey<NavigatorState> navigator;
  late List<WebappSession?> results;

  setUp(() {
    client = _Client();
    navigator = GlobalKey<NavigatorState>();
    results = [];
    lock = ManagementLock(
      account: CloudAccount(baseUrl: _url, token: 'pat'),
      signInFactory: () => client,
      onUnauthorized: (_) {},
    );
  });

  Future<void> pump(WidgetTester tester, {ManagementLock? use}) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async =>
                  results.add(await ensureUnlocked(context, use ?? lock)),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextField, label);
  Finder button(String label) => find.widgetWithText(TextButton, label);
  bool enabled(WidgetTester tester, String label) =>
      tester.widget<TextButton>(button(label)).onPressed != null;
  TextEditingController password(WidgetTester tester) =>
      tester.widget<TextField>(field('Password')).controller!;

  Future<void> fill(
    WidgetTester tester, {
    String email = 'user@example.test',
    String secret = 'secret',
  }) async {
    await tester.enterText(field('E-mail'), email);
    await tester.enterText(field('Password'), secret);
    await tester.pump();
  }

  Future<void> unlock(WidgetTester tester) async {
    await tester.tap(button('Unlock'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the title, the host line and the fields', (tester) async {
    await pump(tester);

    expect(find.text('Unlock management'), findsOneWidget);
    expect(
      find.text(
        'Your e-mail and password will be sent to svr1.supla.org. '
        'Changes stay unlocked for about 20 minutes.',
      ),
      findsOneWidget,
    );
    final email = tester.widget<TextField>(field('E-mail'));
    expect(email.keyboardType, TextInputType.emailAddress);
    expect(email.autocorrect, isFalse);
    expect(email.autofillHints, [AutofillHints.email]);
    final secret = tester.widget<TextField>(field('Password'));
    expect(secret.obscureText, isTrue);
    expect(secret.enableSuggestions, isFalse);
    expect(secret.autocorrect, isFalse);
    expect(secret.autofillHints, [AutofillHints.password]);
    expect(find.byType(AutofillGroup), findsOneWidget);
    lock.dispose();
  });

  testWidgets('Unlock returns the new session', (tester) async {
    await pump(tester);
    await fill(tester, email: '  user@example.test ', secret: ' pass word ');

    await unlock(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(results.single!.token, 'webapp');
    expect(client.sent, [('user@example.test', ' pass word ')]);
    lock.dispose();
  });

  testWidgets('returns the current session without a dialog', (tester) async {
    final current = await lock.unlock('user@example.test', 'secret');

    await pump(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(results, [same(current)]);
    lock.dispose();
  });

  testWidgets('Cancel returns null and sends nothing', (tester) async {
    await pump(tester);
    await fill(tester);

    await tester.tap(button('Cancel'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(results, [null]);
    expect(client.sent, isEmpty);
    lock.dispose();
  });

  testWidgets('Unlock is disabled while a field is empty', (tester) async {
    await pump(tester);
    expect(enabled(tester, 'Unlock'), isFalse);
    await fill(tester, email: '  ');
    expect(enabled(tester, 'Unlock'), isFalse);
    await fill(tester, secret: '');
    expect(enabled(tester, 'Unlock'), isFalse);
    await fill(tester);
    expect(enabled(tester, 'Unlock'), isTrue);
    lock.dispose();
  });

  testWidgets('a running request cannot be repeated or dismissed', (
    tester,
  ) async {
    final gate = Completer<void>();
    client.gate = gate.future;
    await pump(tester);
    await fill(tester);

    // Twice before a rebuild can disable the button.
    await tester.tap(button('Unlock'));
    await tester.tap(button('Unlock'));
    await tester.pump();

    expect(enabled(tester, 'Unlock'), isFalse);
    expect(enabled(tester, 'Cancel'), isFalse);
    await tester.binding.handlePopRoute();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(results, isEmpty);

    gate.complete();
    await tester.pumpAndSettle();
    expect(client.sent, hasLength(1));
    expect(results.single!.token, 'webapp');
    lock.dispose();
  });

  for (final (name, thrown, text) in <(String, Object, String)>[
    (
      'wrong credentials',
      const SignInRefused(SignInRefusal.wrongCredentials),
      'Wrong e-mail or password.',
    ),
    (
      'a locked account',
      const SignInRefused(SignInRefusal.locked),
      'Too many failed attempts. Supla Cloud blocks sign-in for this '
          'e-mail for 20 minutes.',
    ),
    (
      'an inactive account',
      const SignInRefused(SignInRefusal.notConfirmed),
      'This Supla account is not activated yet. Open the link in the '
          'e-mail from Supla.',
    ),
    (
      'no network',
      const NotReachable('Cannot reach the cloud.'),
      'Cannot reach the cloud.',
    ),
    (
      'another account',
      const WrongAccount(),
      'These are the credentials of another account. '
          'Use the account you signed in with.',
    ),
    ('an unexpected error', StateError('boom secret'), 'Could not unlock'),
  ]) {
    testWidgets('$name keeps the dialog usable', (tester) async {
      client.signInError = thrown;
      await pump(tester);
      await fill(tester);

      await unlock(tester);

      expect(find.text(text), findsOneWidget);
      expect(find.textContaining('boom'), findsNothing);
      expect(enabled(tester, 'Cancel'), isTrue);
      expect(results, isEmpty);

      client.signInError = null;
      await unlock(tester);
      expect(results.single!.token, 'webapp');
      lock.dispose();
    });
  }

  testWidgets('Unauthorized closes the dialog and returns null', (
    tester,
  ) async {
    client.accountIdErrors['pat'] = const Unauthorized('token refused');
    await pump(tester);
    await fill(tester);

    await unlock(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('open'), findsOneWidget);
    expect(results, [null]);
    lock.dispose();
  });

  testWidgets('pops nothing once the session end replaced the stack', (
    tester,
  ) async {
    client.accountIdErrors['pat'] = const Unauthorized('token refused');
    final ending = ManagementLock(
      account: lock.account,
      signInFactory: () => client,
      // As the app ends a session: it replaces the whole stack.
      onUnauthorized: (_) => navigator.currentState!.pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => const Text('signed out')),
        (_) => false,
      ),
    );
    await pump(tester, use: ending);
    await fill(tester);

    await unlock(tester);

    expect(find.text('signed out'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    expect(results, [null]);
    ending.dispose();
    lock.dispose();
  });

  for (final (name, close) in <(String, Future<void> Function(WidgetTester))>[
    ('success', (t) => t.tap(find.widgetWithText(TextButton, 'Unlock'))),
    ('Cancel', (t) => t.tap(find.widgetWithText(TextButton, 'Cancel'))),
    ('the back button', (t) => t.binding.handlePopRoute()),
    ('a tap outside', (t) => t.tapAt(const Offset(10, 10))),
  ]) {
    testWidgets('the password is cleared after $name', (tester) async {
      await pump(tester);
      await fill(tester);
      final controller = password(tester);

      await close(tester);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(controller.text, isEmpty);
      lock.dispose();
    });
  }
}
