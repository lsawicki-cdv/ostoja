import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/home/home_screen.dart';
import 'package:ostoja_mobile/entry/flutter/poll_controller.dart';

void main() {
  late List<int> rounds;
  late List<PollController> polls;

  setUp(() {
    rounds = [0, 0, 0, 0];
    polls = [
      for (var i = 0; i < 4; i++)
        PollController(() async => rounds[i]++, shown: i == 0)..onTopRoute(),
    ];
  });

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeScreen(
          channels: const Text('channel tab'),
          groups: const Text('group tab'),
          scenes: const Text('scene tab'),
          schedules: const Text('schedule tab'),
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
  }

  testWidgets('shows Channels first, with the four destinations', (
    tester,
  ) async {
    await pump(tester);
    for (final label in ['Channels', 'Groups', 'Scenes', 'Schedules']) {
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
}
