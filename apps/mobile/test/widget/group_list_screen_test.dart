import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/action_kind.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_group.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/domain/entities/user_icon.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/groups/group_list_controller.dart';
import 'package:ostoja_mobile/entry/flutter/groups/group_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/pending_tracker.dart';
import 'package:ostoja_mobile/use_cases/execute_group_action.dart';
import 'package:ostoja_mobile/use_cases/list_channel_groups.dart';
import 'package:ostoja_mobile/use_cases/load_user_icons.dart';

import '../unit/use_cases/fake_channel_group_repository.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

class _Icons implements LoadUserIcons {
  @override
  Future<Map<int, UserIcon>> call(Iterable<int?> ids) async => {
    5: UserIcon(id: 5, images: [_png, _png]),
  };
}

const _home = Location(id: 1, caption: 'Home');
const _garage = Location(id: 2, caption: 'Garage');

ChannelGroup _group(
  int id,
  String caption, {
  ChannelFunction function = ChannelFunction.powerSwitch,
  Set<ActionKind> actions = const {ActionKind.turnOn, ActionKind.turnOff},
  List<GroupMember>? members,
  Location location = _home,
  int? iconId,
}) => ChannelGroup(
  id: id,
  caption: caption,
  location: location,
  function: function,
  actions: actions,
  userIconId: iconId,
  members:
      members ??
      const [
        GroupMember(channelId: 1, online: true, state: SwitchState(on: true)),
        GroupMember(channelId: 2, online: true, state: SwitchState(on: false)),
        GroupMember(channelId: 3, online: true, state: SwitchState(on: true)),
      ],
);

ChannelGroup _shutters({List<GroupMember>? members}) => _group(
  1,
  'Blinds',
  function: ChannelFunction.rollerShutter,
  actions: const {ActionKind.reveal, ActionKind.shut, ActionKind.stop},
  members:
      members ??
      const [
        GroupMember(
          channelId: 1,
          online: true,
          state: ShutterState(shutPercent: 0),
        ),
      ],
);

ChannelGroup _valve(bool flooding, {bool online = true}) => _group(
  1,
  'Water',
  function: ChannelFunction.valve,
  actions: const {ActionKind.open, ActionKind.close},
  members: [
    GroupMember(
      channelId: 1,
      online: online,
      state: ValveState(
        closed: false,
        manuallyClosed: false,
        flooding: flooding,
      ),
    ),
  ],
);

void main() {
  late FakeChannelGroupRepository repo;
  late PendingTracker tracker;
  late GroupListController controller;

  setUp(() {
    repo = FakeChannelGroupRepository();
    tracker = PendingTracker();
    controller = GroupListController(
      listGroups: ListChannelGroups(repo),
      executeAction: ExecuteGroupAction(repo),
      loadUserIcons: _Icons(),
      tracker: tracker,
      onUnauthorized: (_) {},
    );
  });

  tearDown(() {
    controller.dispose();
    tracker.dispose();
  });

  Future<void> show(
    WidgetTester tester,
    List<ChannelGroup> groups, {
    double? width,
  }) async {
    if (width != null) {
      tester.view.physicalSize = Size(width, 4000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    repo.groups = groups;
    await controller.poll.refreshNow();
    controller.poll.onCovered();
    await tester.pumpWidget(
      MaterialApp(home: GroupListScreen(controller: controller)),
    );
    await tester.pump();
    await tester.pump();
  }

  for (final (width, columns) in [
    (359.0, 2),
    (599.0, 2),
    (600.0, 3),
    (839.0, 3),
    (840.0, 3),
    (900.0, 3),
    (1600.0, 6),
  ]) {
    testWidgets('$columns columns at $width dp', (tester) async {
      await show(tester, [
        for (var i = 1; i <= 6; i++) _group(i, 'Group$i'),
      ], width: width);
      final tops = {
        for (var i = 1; i <= 6; i++)
          tester.getTopLeft(find.byKey(Key('group-card-$i'))).dy,
      };
      expect(tops.length, 6 ~/ columns);
    });
  }

  bool enabled(WidgetTester tester, String label) =>
      tester.widget<TextButton>(find.widgetWithText(TextButton, label)).enabled;

  testWidgets('groups are in sections by location', (tester) async {
    await show(tester, [
      _group(1, 'Lamps'),
      _group(2, 'Doors', location: _garage),
    ]);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Garage'), findsOneWidget);
    expect(find.text('Lamps'), findsOneWidget);
    expect(find.text('Doors'), findsOneWidget);
  });

  testWidgets('an empty list says where to create groups', (tester) async {
    await show(tester, []);
    expect(
      find.text('No channel groups. Create them in Supla Cloud.'),
      findsOneWidget,
    );
  });

  testWidgets('the summary line counts the members', (tester) async {
    await show(tester, [_group(1, 'Lamps')]);
    expect(find.text('2 of 3 on'), findsOneWidget);
  });

  testWidgets('a switch group has Turn on and Turn off only', (tester) async {
    await show(tester, [_group(1, 'Lamps')]);
    expect(find.text('Turn on'), findsOneWidget);
    expect(find.text('Turn off'), findsOneWidget);
    expect(find.text('Stop'), findsNothing);
    expect(find.text('Open'), findsNothing);
  });

  testWidgets('a shutter group has Reveal, Shut and Stop', (tester) async {
    await show(tester, [_shutters()]);
    expect(find.text('Reveal'), findsOneWidget);
    expect(find.text('Shut'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Turn on'), findsNothing);
  });

  testWidgets('a gate group has Open, Close and Open/close', (tester) async {
    await show(tester, [
      _group(
        1,
        'Gates',
        function: ChannelFunction.gate,
        actions: const {
          ActionKind.open,
          ActionKind.close,
          ActionKind.openClose,
        },
        members: const [
          GroupMember(channelId: 1, online: true, state: BinaryState(hi: true)),
        ],
      ),
    ]);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Open/close'), findsOneWidget);
  });

  testWidgets('a roller garage door group has Open, Close and Stop', (
    tester,
  ) async {
    await show(tester, [
      _group(
        1,
        'Doors',
        function: ChannelFunction.rollerGarageDoor,
        actions: const {ActionKind.reveal, ActionKind.shut, ActionKind.stop},
        members: const [
          GroupMember(
            channelId: 1,
            online: true,
            state: ShutterState(shutPercent: 0),
          ),
        ],
      ),
    ]);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Reveal'), findsNothing);
  });

  testWidgets('all buttons are disabled when no member is online', (
    tester,
  ) async {
    await show(tester, [
      _group(
        1,
        'Lamps',
        members: const [
          GroupMember(
            channelId: 1,
            online: false,
            state: SwitchState(on: true),
          ),
        ],
      ),
    ]);
    expect(find.text('All offline'), findsOneWidget);
    expect(enabled(tester, 'Turn on'), isFalse);
    expect(enabled(tester, 'Turn off'), isFalse);
  });

  testWidgets('a group with some members offline is still usable', (
    tester,
  ) async {
    await show(tester, [
      _group(
        1,
        'Lamps',
        members: const [
          GroupMember(channelId: 1, online: true, state: SwitchState(on: true)),
          GroupMember(
            channelId: 2,
            online: false,
            state: SwitchState(on: false),
          ),
        ],
      ),
    ]);
    expect(find.textContaining('1 offline'), findsOneWidget);
    expect(enabled(tester, 'Turn on'), isTrue);
    expect(enabled(tester, 'Turn off'), isTrue);
  });

  testWidgets('a valve group with a flooded member cannot open', (
    tester,
  ) async {
    await show(tester, [_valve(true)]);
    expect(enabled(tester, 'Open'), isFalse);
    expect(enabled(tester, 'Close'), isTrue);
  });

  testWidgets('a switch group sends without a dialog', (tester) async {
    await show(tester, [_group(1, 'Lamps')]);
    await tester.tap(find.text('Turn on'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repo.executed, [(1, const TurnOn())]);
    await tester.pump(PendingTracker.timeout);
  });

  testWidgets('a valve group asks first; Cancel sends nothing', (tester) async {
    await show(tester, [_valve(false)]);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Open Water?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(repo.executed, isEmpty);

    await tester.tap(find.widgetWithText(TextButton, 'Open'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Open'),
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.executed, [(1, const Open())]);
  });

  testWidgets('a gate group asks before Open', (tester) async {
    await show(tester, [
      _group(
        1,
        'Gates',
        function: ChannelFunction.gate,
        actions: const {ActionKind.open},
        members: const [
          GroupMember(channelId: 1, online: true, state: BinaryState(hi: true)),
        ],
      ),
    ]);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Open Gates?'), findsOneWidget);
  });

  testWidgets('a shutter group Stop never asks', (tester) async {
    await show(tester, [_shutters()]);
    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.byType(AlertDialog), findsNothing);
    expect(repo.executed, [(1, const Stop())]);
  });

  testWidgets('after an action the card shows pending, then not confirmed', (
    tester,
  ) async {
    await show(tester, [_group(1, 'Lamps')]);
    await tester.tap(find.text('Turn on'));
    await tester.pump();
    await tester.pump();
    expect(find.text('pending'), findsOneWidget);
    await tester.pump(PendingTracker.timeout + const Duration(seconds: 1));
    expect(find.text('Not confirmed by the device'), findsOneWidget);
  });

  testWidgets('a rejected action shows its message on the card', (
    tester,
  ) async {
    await show(tester, [_group(1, 'Lamps')]);
    repo.error = const ActionRejected('Group is busy');
    await tester.tap(find.text('Turn on'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Group is busy'), findsOneWidget);
  });

  testWidgets('a user icon shows its image, else the function icon', (
    tester,
  ) async {
    await show(tester, [_group(1, 'Lamps'), _group(2, 'Spare', iconId: 5)]);
    await tester.pump();
    expect(find.byType(Image), findsOneWidget);
    expect(
      find.byIcon(builtInIcon(ChannelFunction.powerSwitch)),
      findsOneWidget,
    );
  });
}
