import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/cloud_account.dart';
import 'package:ostoja_mobile/domain/entities/personal_token.dart';
import 'package:ostoja_mobile/entry/flutter/home/home_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/management_lock.dart';
import 'package:ostoja_mobile/entry/flutter/poll_controller.dart';
import 'package:ostoja_mobile/entry/flutter/ui/layout.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';

import '../app_fonts.dart';
import '../unit/use_cases/fake_password_sign_in.dart';

void main() {
  late List<int> rounds;
  late List<PollController> polls;
  late FakePasswordSignIn signIn;
  late ManagementLock lock;

  setUp(() {
    rounds = [0, 0, 0, 0];
    polls = [
      for (var i = 0; i < 4; i++)
        PollController(() async => rounds[i]++, shown: i == 0)..onTopRoute(),
    ];
    final cloud = Uri.parse('https://svr1.supla.org');
    signIn = FakePasswordSignIn(
      session: WebappSession(
        baseUrl: cloud,
        token: 'webapp',
        expiresIn: const Duration(minutes: 20),
      ),
      token: 'unused',
    );
    lock = ManagementLock(
      account: CloudAccount(baseUrl: cloud, token: 'pat'),
      signInFactory: () => signIn,
      onUnauthorized: (_) {},
    );
  });

  Future<void> pump(
    WidgetTester tester, {
    Widget? channels,
    ThemeData? theme,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: HomeScreen(
          management: lock,
          channels: channels ?? const Text('channel tab'),
          groups: const Text('group tab'),
          scenes: const Text('scene tab'),
          schedules: const Text('schedule tab'),
          manage: const Text('manage tab'),
          channelsPoll: polls[0],
          groupsPoll: polls[1],
          scenesPoll: polls[2],
          schedulesPoll: polls[3],
        ),
      ),
    );
  }

  // Timers must be gone before the framework's end-of-test check.
  Future<void> finish(WidgetTester tester) async {
    for (final p in polls) {
      p.dispose();
    }
    await tester.pumpWidget(const SizedBox());
    // Cancels the expiry timer of an unlocked lock.
    lock.dispose();
  }

  testWidgets('shows Channels first, with the five destinations', (
    tester,
  ) async {
    await pump(tester);
    for (final label in [
      'Channels',
      'Groups',
      'Scenes',
      'Schedules',
      'Manage',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('channel tab'), findsOneWidget);
    expect(find.text('group tab'), findsNothing);
    await finish(tester);
  });

  testWidgets('selecting a tab switches the poll and keeps the others', (
    tester,
  ) async {
    await pump(tester);
    expect(rounds, [1, 0, 0, 0]);
    await tester.tap(find.text('Groups'));
    await tester.pump();
    expect(find.text('group tab'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(rounds, [1, 2, 0, 0]);
    await tester.tap(find.text('Scenes'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 10));
    expect(rounds, [1, 2, 2, 0]);
    await tester.tap(find.text('Schedules'));
    await tester.pump();
    expect(find.text('schedule tab'), findsOneWidget);
    await tester.pump(const Duration(seconds: 10));
    expect(rounds, [1, 2, 2, 2]);
    await tester.tap(find.text('Channels'));
    await tester.pump();
    expect(rounds, [2, 2, 2, 2]);
    await finish(tester);
  });

  testWidgets('tapping the selected tab does nothing', (tester) async {
    await pump(tester);
    await tester.tap(find.text('Channels'));
    await tester.pump();
    expect(rounds, [1, 0, 0, 0]);
    await finish(tester);
  });

  for (final width in [wideWindow - 1, wideWindow]) {
    testWidgets('no poll runs while Manage is shown, at $width dp', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await pump(tester);
      await tester.tap(find.text('Groups'));
      await tester.pump();
      await tester.tap(find.text('Manage'));
      await tester.pump();
      expect(find.text('manage tab'), findsOneWidget);
      await tester.pump(const Duration(minutes: 2));
      expect(rounds, [1, 1, 0, 0]);
      await tester.tap(find.text('Groups'));
      await tester.pump();
      expect(rounds, [1, 2, 0, 0]);
      await tester.pump(const Duration(seconds: 10));
      expect(rounds, [1, 3, 0, 0]);
      await finish(tester);
    });
  }

  Future<void> pumpAt(
    WidgetTester tester,
    double width, {
    Widget? channels,
  }) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pump(tester, channels: channels);
  }

  testWidgets('839 dp shows the bar and no rail', (tester) async {
    await pumpAt(tester, wideWindow - 1);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    await finish(tester);
  });

  testWidgets('840 dp shows the rail with five destinations, no bar', (
    tester,
  ) async {
    await pumpAt(tester, wideWindow);
    expect(find.byType(NavigationBar), findsNothing);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(
      [for (final d in rail.destinations) (d.label as Text).data],
      ['Channels', 'Groups', 'Scenes', 'Schedules', 'Manage'],
    );
    await finish(tester);
  });

  testWidgets('rail selection hides and shows polls', (tester) async {
    await pumpAt(tester, wideWindow);
    expect(rounds, [1, 0, 0, 0]);
    await tester.tap(find.text('Groups'));
    await tester.pump();
    expect(rounds, [1, 1, 0, 0]);
    expect(find.text('group tab'), findsOneWidget);
    expect(find.text('channel tab'), findsNothing);
    await finish(tester);
  });

  Future<void> unlock(WidgetTester tester) async {
    await lock.unlock('a@example.test', 'pw');
    await tester.pump();
  }

  final banner = find.text('Management unlocked');
  final lockButton = find.widgetWithText(TextButton, 'Lock');

  testWidgets('no banner while locked', (tester) async {
    await pump(tester);
    expect(banner, findsNothing);
    expect(lockButton, findsNothing);
    await finish(tester);
  });

  testWidgets('839 dp shows the banner above the bar', (tester) async {
    await pumpAt(tester, wideWindow - 1);
    await unlock(tester);
    expect(lockButton, findsOneWidget);
    final bar = tester.getRect(find.byType(NavigationBar));
    expect(tester.getRect(banner).bottom, lessThanOrEqualTo(bar.top));
    expect(tester.getRect(lockButton).bottom, lessThanOrEqualTo(bar.top));
    await finish(tester);
  });

  testWidgets('840 dp shows the banner under the tabs, beside the rail', (
    tester,
  ) async {
    await pumpAt(tester, wideWindow);
    await unlock(tester);
    expect(lockButton, findsOneWidget);
    final rail = tester.getRect(find.byType(NavigationRail));
    expect(tester.getRect(banner).left, greaterThanOrEqualTo(rail.right));
    final tabs = tester.getRect(find.byType(IndexedStack));
    expect(tester.getRect(banner).top, greaterThanOrEqualTo(tabs.bottom));
    expect(tester.getRect(lockButton).top, greaterThanOrEqualTo(tabs.bottom));
    await finish(tester);
  });

  testWidgets('the banner shows over the Manage tab too', (tester) async {
    await pump(tester);
    await unlock(tester);
    await tester.tap(find.text('Manage'));
    await tester.pump();
    expect(find.text('manage tab'), findsOneWidget);
    expect(banner, findsOneWidget);
    expect(lockButton, findsOneWidget);
    await finish(tester);
  });

  testWidgets('Lock removes the banner and revokes', (tester) async {
    await pump(tester);
    await unlock(tester);
    await tester.tap(lockButton);
    await tester.pump();
    expect(banner, findsNothing);
    expect(lock.session, isNull);
    expect(signIn.revoked, ['webapp']);
    await finish(tester);
  });

  testWidgets('the banner goes away when the unlock expires', (tester) async {
    await pump(tester);
    await unlock(tester);
    expect(banner, findsOneWidget);
    await tester.pump(const Duration(minutes: 20));
    expect(banner, findsNothing);
    await finish(tester);
  });

  // A device with a system bar or cutout; the view is 1 px per dp.
  void inset(WidgetTester tester) {
    const padding = FakeViewPadding(left: 40, right: 40, bottom: 48);
    tester.view.padding = padding;
    tester.view.viewPadding = padding;
  }

  final bannerSurface = find
      .ancestor(of: banner, matching: find.byType(Material))
      .first;

  testWidgets('a locked wide screen leaves the bottom inset to the tabs', (
    tester,
  ) async {
    inset(tester);
    late double seen;
    await pumpAt(
      tester,
      wideWindow,
      channels: Builder(
        builder: (context) {
          seen = MediaQuery.paddingOf(context).bottom;
          return const SizedBox.expand();
        },
      ),
    );
    expect(tester.getRect(find.byType(IndexedStack)).bottom, 800);
    expect(seen, 48);
    await finish(tester);
  });

  testWidgets('an unlocked wide banner takes over the bottom inset', (
    tester,
  ) async {
    inset(tester);
    late double seen;
    await pumpAt(
      tester,
      wideWindow,
      channels: Builder(
        builder: (context) {
          seen = MediaQuery.paddingOf(context).bottom;
          return const SizedBox.expand();
        },
      ),
    );
    await unlock(tester);
    final surface = tester.getRect(bannerSurface);
    expect(tester.getRect(find.byType(IndexedStack)).bottom, surface.top);
    expect(surface.bottom, 800);
    expect(seen, 0);
    expect(tester.getRect(lockButton).bottom, lessThanOrEqualTo(800 - 48));
    await tester.tap(lockButton);
    await tester.pump();
    expect(tester.getRect(find.byType(IndexedStack)).bottom, 800);
    expect(seen, 48);
    await finish(tester);
  });

  testWidgets(
    'a wide banner clears the right inset, not the rail\'s left one',
    (tester) async {
      inset(tester);
      await pumpAt(tester, wideWindow);
      await unlock(tester);
      final rail = tester.getRect(find.byType(NavigationRail));
      expect(
        tester.getRect(find.byIcon(Icons.lock_open)).left,
        rail.right + 16,
      );
      expect(
        tester.getRect(lockButton).right,
        lessThanOrEqualTo(wideWindow - 40),
      );
      await finish(tester);
    },
  );

  testWidgets('a narrow banner clears the side insets only', (tester) async {
    inset(tester);
    await pumpAt(tester, wideWindow - 1);
    await unlock(tester);
    final surface = tester.getRect(bannerSurface);
    expect(surface.left, 0);
    expect(surface.right, wideWindow - 1);
    expect(
      tester.getRect(find.byIcon(Icons.lock_open)).left,
      greaterThanOrEqualTo(40),
    );
    expect(
      tester.getRect(lockButton).right,
      lessThanOrEqualTo(wideWindow - 1 - 40),
    );
    // The bar below handles the bottom inset.
    expect(surface.bottom, tester.getRect(find.byType(NavigationBar)).top);
    expect(surface.bottom, tester.getRect(lockButton).bottom + 4);
    await finish(tester);
  });

  for (final width in [wideWindow - 1, wideWindow]) {
    testWidgets('a tab keeps its scroll position at $width dp', (tester) async {
      const list = Key('list');
      inset(tester);
      await pumpAt(
        tester,
        width,
        channels: ListView(
          key: list,
          children: [
            for (var i = 0; i < 50; i++)
              SizedBox(height: 100, child: Text('$i')),
          ],
        ),
      );
      double offset() => tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byKey(list),
              matching: find.byType(Scrollable),
            ),
          )
          .position
          .pixels;
      await tester.drag(find.byKey(list), const Offset(0, -500));
      await tester.pump();
      final scrolled = offset();
      expect(scrolled, greaterThan(0));
      await unlock(tester);
      expect(banner, findsOneWidget);
      expect(offset(), scrolled);
      await tester.tap(lockButton);
      await tester.pump();
      expect(banner, findsNothing);
      expect(offset(), scrolled);
      await finish(tester);
    });
  }

  // A status bar, and a cutout left of the rail; the view is 1 px per dp.
  Future<void> pumpUnderStatusBar(
    WidgetTester tester,
    Brightness brightness, {
    double width = 880,
    double top = 24,
  }) async {
    tester.view.physicalSize = Size(width, 360);
    tester.view.devicePixelRatio = 1;
    final padding = FakeViewPadding(top: top, left: 40);
    tester.view.padding = padding;
    tester.view.viewPadding = padding;
    addTearDown(tester.view.reset);
    await pump(tester, theme: ostojaTheme(brightness));
  }

  Finder stripOf(Brightness brightness) {
    final colour = ostojaTheme(brightness).appBarTheme.backgroundColor;
    return find.byWidgetPredicate(
      (w) => w is DecoratedBox && w.decoration == BoxDecoration(color: colour),
    );
  }

  for (final brightness in Brightness.values) {
    final theme = brightness.name;

    testWidgets('the strip above the rail has the app bar colour, $theme', (
      tester,
    ) async {
      await pumpUnderStatusBar(tester, brightness);
      final rail = tester.getRect(find.byType(NavigationRail));
      expect(
        tester.getRect(stripOf(brightness)),
        Rect.fromLTWH(0, 0, rail.width, 24),
      );
      // It takes no taps, and the destinations still do.
      expect(stripOf(brightness).hitTestable(), findsNothing);
      for (final (label, tab) in [
        ('Groups', 'group tab'),
        ('Scenes', 'scene tab'),
        ('Schedules', 'schedule tab'),
        ('Manage', 'manage tab'),
        ('Channels', 'channel tab'),
      ]) {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.text(tab), findsOneWidget);
      }
      await finish(tester);
    });

    testWidgets('no strip without a top inset, $theme', (tester) async {
      await pumpUnderStatusBar(tester, brightness, top: 0);
      expect(find.byType(NavigationRail), findsOneWidget);
      expect(stripOf(brightness), findsNothing);
      await finish(tester);
    });

    testWidgets('no strip in a narrow window, $theme', (tester) async {
      await pumpUnderStatusBar(tester, brightness, width: wideWindow - 1);
      expect(find.byType(NavigationBar), findsOneWidget);
      expect(stripOf(brightness), findsNothing);
      await finish(tester);
    });
  }

  // Last: the loaded fonts stay for the rest of the file.
  group('with the app fonts', () {
    // The test font is about twice as wide as Inter.
    setUpAll(loadAppFonts);

    // The width, the system's text scale and the one the labels get.
    for (final (width, scale, drawn) in [
      (320.0, 1.0, 1.0),
      (320.0, 2.0, 1.0),
      (360.0, 2.0, 1.125),
      (416.0, 2.0, 1.3),
    ]) {
      testWidgets('each takes one line at $width dp, text scale $scale', (
        tester,
      ) async {
        tester.view.physicalSize = Size(width, 640);
        tester.view.devicePixelRatio = 1;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(
          MaterialApp(
            theme: ostojaTheme(Brightness.light),
            home: HomeScreen(
              management: lock,
              channels: const SizedBox(),
              groups: const SizedBox(),
              scenes: const SizedBox(),
              schedules: const SizedBox(),
              manage: const SizedBox(),
              channelsPoll: polls[0],
              groupsPoll: polls[1],
              scenesPoll: polls[2],
              schedulesPoll: polls[3],
            ),
          ),
        );
        for (final label in [
          'Channels',
          'Groups',
          'Scenes',
          'Schedules',
          'Manage',
        ]) {
          final paragraph = tester.renderObject<RenderParagraph>(
            find.text(label),
          );
          final lines = paragraph.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: label.length),
          );
          expect(
            {for (final box in lines) box.top},
            hasLength(1),
            reason: label,
          );
          expect(
            paragraph.textScaler.scale(10),
            moreOrLessEquals(10 * drawn),
            reason: label,
          );
        }
        await finish(tester);
      });
    }

    // Landscape phones: five destinations are taller than the window.
    for (final (size, scale) in const [
      (Size(880, 360), 1.0),
      (Size(880, 360), 2.0),
      (Size(854, 384), 1.3),
      (Size(854, 384), 2.0),
    ]) {
      testWidgets('the rail reaches Manage at '
          '${size.width.toInt()}x${size.height.toInt()}, text scale $scale', (
        tester,
      ) async {
        const padding = FakeViewPadding(top: 24, bottom: 24);
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        tester.view.padding = padding;
        tester.view.viewPadding = padding;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pump(tester, theme: ostojaTheme(Brightness.light));

        Future<void> open(String label) async {
          await tester.ensureVisible(find.text(label));
          await tester.pumpAndSettle();
          await tester.tap(find.text(label));
          await tester.pumpAndSettle();
        }

        await open('Manage');
        expect(find.text('manage tab'), findsOneWidget);
        // Again with the unlock banner beside the rail.
        await unlock(tester);
        await open('Channels');
        await open('Manage');
        expect(banner, findsOneWidget);
        expect(find.text('manage tab'), findsOneWidget);
        await finish(tester);
      });
    }
  });
}
