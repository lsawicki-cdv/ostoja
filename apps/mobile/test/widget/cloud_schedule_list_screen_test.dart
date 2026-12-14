import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/cloud_schedule.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/cloud_schedules/cloud_schedule_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/cloud_schedules/cloud_schedule_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/error_banner.dart';
import 'package:ostoja_mobile/entry/flutter/ui/channel_card.dart';
import 'package:ostoja_mobile/use_cases/disable_cloud_schedule.dart';
import 'package:ostoja_mobile/use_cases/enable_cloud_schedule.dart';
import 'package:ostoja_mobile/use_cases/list_cloud_schedules.dart';

import '../unit/use_cases/fake_cloud_schedule_repository.dart';

// A Monday, local time.
final _now = DateTime(2026, 12, 14, 9);

CloudSchedule _s(
  int id, {
  String? caption = 'Morning',
  ScheduleTarget? target,
  CloudScheduleMode mode = CloudScheduleMode.daily,
  bool enabled = true,
  DateTime? nextRun,
  bool failed = false,
}) => CloudSchedule(
  id: id,
  caption: caption,
  target:
      target ??
      const ScheduleTarget(
        kind: ScheduleTargetKind.channel,
        id: 1,
        caption: 'Lamp',
        function: ChannelFunction.powerSwitch,
      ),
  mode: mode,
  enabled: enabled,
  nextRun: nextRun,
  lastRunFailed: failed,
);

class _SlowRepo extends FakeCloudScheduleRepository {
  final gate = Completer<void>();

  @override
  Future<void> disable(int id) async {
    await gate.future;
    await super.disable(id);
  }
}

void main() {
  late FakeCloudScheduleRepository repo;
  late CloudScheduleListController controller;

  setUp(() {
    repo = FakeCloudScheduleRepository();
    controller = CloudScheduleListController(
      listCloudSchedules: ListCloudSchedules(repo),
      enableCloudSchedule: EnableCloudSchedule(repo),
      disableCloudSchedule: DisableCloudSchedule(repo),
      onUnauthorized: (_) {},
    );
  });

  tearDown(() => controller.dispose());

  Future<void> show(
    WidgetTester tester,
    List<CloudSchedule> items, {
    double? width,
  }) async {
    if (width != null) {
      tester.view.physicalSize = Size(width, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    repo.schedules = items;
    await controller.poll.refreshNow();
    controller.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(
        home: CloudScheduleListScreen(controller: controller, now: () => _now),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  testWidgets('cards are 720 dp wide and centred in a wide window', (
    tester,
  ) async {
    await show(tester, [_s(1)], width: 1600);
    final card = find.byKey(const Key('schedule-card-1'));
    expect(tester.getSize(card).width, 720 - 32);
    expect(tester.getCenter(card).dx, 800);
  });

  testWidgets('cards are 720 dp wide at 840 dp', (tester) async {
    await show(tester, [_s(1)], width: 840);
    final card = find.byKey(const Key('schedule-card-1'));
    expect(tester.getSize(card).width, 720 - 32);
    expect(tester.getCenter(card).dx, 420);
  });

  testWidgets('cards fill the width below 840 dp', (tester) async {
    await show(tester, [_s(1)], width: 839);
    expect(
      tester.getSize(find.byKey(const Key('schedule-card-1'))).width,
      839 - 32,
    );
  });

  double top(WidgetTester t, String text) => t.getTopLeft(find.text(text)).dy;

  testWidgets('sections have icons, shown names and are sorted', (
    tester,
  ) async {
    await show(tester, [
      _s(
        1,
        target: const ScheduleTarget(
          kind: ScheduleTargetKind.scene,
          id: 9,
          caption: ' ',
        ),
      ),
      _s(
        2,
        target: const ScheduleTarget(
          kind: ScheduleTargetKind.group,
          id: 4,
          caption: 'Blinds',
          function: ChannelFunction.rollerShutter,
        ),
      ),
      _s(
        3,
        target: const ScheduleTarget(kind: ScheduleTargetKind.channel, id: 5),
      ),
      _s(4),
    ]);
    expect(find.text('Unnamed scene'), findsOneWidget);
    expect(find.text('Unnamed channel'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
    expect(find.byIcon(Icons.schedule), findsOneWidget);
    expect(
      find.byIcon(builtInIcon(ChannelFunction.powerSwitch)),
      findsOneWidget,
    );
    expect(
      find.byIcon(builtInIcon(ChannelFunction.rollerShutter)),
      findsOneWidget,
    );
    expect(top(tester, 'Blinds') < top(tester, 'Lamp'), isTrue);
    expect(top(tester, 'Lamp') < top(tester, 'Unnamed channel'), isTrue);
    expect(
      top(tester, 'Unnamed channel') < top(tester, 'Unnamed scene'),
      isTrue,
    );
  });

  testWidgets('schedules are sorted by shown caption, then id', (tester) async {
    await show(tester, [
      _s(1, caption: 'Zed'),
      _s(2, caption: null),
      _s(3, caption: 'Alpha'),
    ]);
    expect(top(tester, 'Alpha') < top(tester, 'Untitled schedule'), isTrue);
    expect(top(tester, 'Untitled schedule') < top(tester, 'Zed'), isTrue);
  });

  testWidgets('card lines', (tester) async {
    await show(tester, [
      _s(1, caption: 'A', nextRun: DateTime(2026, 12, 14, 7, 30)),
      _s(2, caption: 'B', nextRun: DateTime(2026, 12, 15, 7, 30)),
      _s(
        3,
        caption: 'C',
        nextRun: DateTime(2026, 12, 15, 7, 30).add(const Duration(days: 1)),
      ),
      _s(4, caption: 'D', mode: CloudScheduleMode.once),
      _s(5, caption: 'E', enabled: false, mode: CloudScheduleMode.minutely),
      _s(6, caption: 'F', mode: CloudScheduleMode.crontab),
      _s(7, caption: 'G', mode: CloudScheduleMode.unknown, failed: true),
    ]);
    expect(find.text('Daily · next today 07:30'), findsOneWidget);
    expect(find.text('Daily · next tomorrow 07:30'), findsOneWidget);
    expect(find.text('Daily · next Wed 16 Dec 07:30'), findsOneWidget);
    expect(find.text('Once · no run in the next days'), findsOneWidget);
    expect(find.text('Repeating · Off'), findsOneWidget);
    expect(find.text('Custom · no run in the next days'), findsOneWidget);
    expect(find.text('Schedule · no run in the next days'), findsOneWidget);
    final failed = tester.widget<Text>(find.text('Last run failed'));
    final theme = Theme.of(tester.element(find.text('Last run failed')));
    expect(failed.style!.color, theme.colorScheme.error);
  });

  testWidgets('turning on asks, Cancel sends nothing, confirm enables once', (
    tester,
  ) async {
    await show(tester, [_s(1, enabled: false)]);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.text('Turn on Morning?'), findsOneWidget);
    expect(
      find.text('The cloud will then act on Lamp by itself.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.calls.where((c) => c.startsWith('enable')), isEmpty);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();
    expect(repo.calls.where((c) => c.startsWith('enable')), ['enable 1']);
  });

  testWidgets('a second tap while the dialog is open shows no second one', (
    tester,
  ) async {
    await show(tester, [_s(1, enabled: false)]);
    final onChanged = tester.widget<Switch>(find.byType(Switch)).onChanged!;
    onChanged(true);
    onChanged(true);
    await tester.pumpAndSettle();
    expect(find.text('Turn on Morning?'), findsOneWidget);
  });

  testWidgets('turning off sends without a dialog', (tester) async {
    await show(tester, [_s(1)]);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repo.calls.where((c) => c.startsWith('disable')), ['disable 1']);
  });

  testWidgets('the switch is disabled while busy and is labelled', (
    tester,
  ) async {
    final slow = _SlowRepo();
    controller.dispose();
    controller = CloudScheduleListController(
      listCloudSchedules: ListCloudSchedules(slow),
      enableCloudSchedule: EnableCloudSchedule(slow),
      disableCloudSchedule: DisableCloudSchedule(slow),
      onUnauthorized: (_) {},
    );
    repo = slow;
    await show(tester, [_s(1)]);
    final handle = tester.ensureSemantics();
    expect(find.bySemanticsLabel(RegExp('Schedule: Morning')), findsOneWidget);
    handle.dispose();
    final pending = controller.disable(_s(1));
    await tester.pump();
    expect(tester.widget<Switch>(find.byType(Switch)).onChanged, isNull);
    slow.gate.complete();
    await pending;
    await tester.pump();
  });

  testWidgets('an action error shows under the card', (tester) async {
    await show(tester, [_s(1, enabled: false)]);
    repo.error = const ActionRejected('This schedule has no future run.');
    await controller.enable(_s(1, enabled: false));
    await tester.pump();
    expect(find.byType(ActionErrorLine), findsOneWidget);
    expect(find.text('This schedule has no future run.'), findsOneWidget);
  });

  testWidgets('an empty list says where to create schedules', (tester) async {
    await show(tester, []);
    expect(
      find.text('No schedules. Create them in Supla Cloud.'),
      findsOneWidget,
    );
  });

  testWidgets('a failed refresh shows the banner', (tester) async {
    repo.error = const NotReachable('down');
    await controller.poll.refreshNow().catchError((_) {});
    controller.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(home: CloudScheduleListScreen(controller: controller)),
    );
    await tester.pump();
    expect(find.byType(ErrorBanner), findsOneWidget);
  });
}
