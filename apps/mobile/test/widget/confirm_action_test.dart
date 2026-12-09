import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/channel.dart';
import 'package:ostoja_mobile/domain/entities/channel_action.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/channel_state.dart';
import 'package:ostoja_mobile/domain/entities/location.dart';
import 'package:ostoja_mobile/entry/flutter/ui/confirm_action.dart';

import '../support/channel_actions.dart';

Channel _channel(int id, ChannelFunction f, ChannelState state) => Channel(
  id: id,
  caption: 'Gate $id',
  location: const Location(id: 1, caption: 'Home'),
  function: f,
  state: state,
  online: true,
  actions: actionsFor(f),
);

void main() {
  final garage = _channel(
    1,
    ChannelFunction.rollerGarageDoor,
    const ShutterState(),
  );
  final other = _channel(
    2,
    ChannelFunction.rollerGarageDoor,
    const ShutterState(),
  );
  final plug = _channel(3, ChannelFunction.powerSwitch, const SwitchState());
  late BuildContext context;

  Future<void> pumpHost(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (c) {
          context = c;
          return const Scaffold();
        },
      ),
    ),
  );

  testWidgets('asks "Open <caption>?" with Cancel and Open', (tester) async {
    await pumpHost(tester);
    bool? result;
    confirmAction(context, garage, const Reveal()).then((v) => result = v);
    await tester.pumpAndSettle();
    expect(find.text('Open Gate 1?'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Cancel'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Open'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Open'));
    await tester.pumpAndSettle();
    expect(result, isTrue);
  });

  testWidgets('Cancel completes false', (tester) async {
    await pumpHost(tester);
    bool? result;
    confirmAction(context, garage, const Reveal()).then((v) => result = v);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('the back button completes false', (tester) async {
    await pumpHost(tester);
    bool? result;
    confirmAction(context, garage, const Reveal()).then((v) => result = v);
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('a tap on the barrier completes false', (tester) async {
    await pumpHost(tester);
    bool? result;
    confirmAction(context, garage, const Reveal()).then((v) => result = v);
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(2, 2));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('a second call for the same channel gives no second dialog', (
    tester,
  ) async {
    await pumpHost(tester);
    bool? first;
    bool? second;
    confirmAction(context, garage, const Reveal()).then((v) => first = v);
    confirmAction(context, garage, const Reveal()).then((v) => second = v);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(second, isFalse);
    expect(first, isNull);
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(first, isTrue);
  });

  testWidgets('after the dialog closes a new call shows it again', (
    tester,
  ) async {
    await pumpHost(tester);
    confirmAction(context, garage, const Reveal());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    confirmAction(context, garage, const Reveal());
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('Stop and unconfirmed functions complete true with no dialog', (
    tester,
  ) async {
    await pumpHost(tester);
    confirmAction(context, garage, const Reveal());
    await tester.pumpAndSettle();
    expect(await confirmAction(context, garage, const Stop()), isTrue);
    expect(await confirmAction(context, plug, const TurnOn()), isTrue);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('another channel gets its own dialog', (tester) async {
    await pumpHost(tester);
    confirmAction(context, garage, const Reveal());
    await tester.pumpAndSettle();
    final result = confirmAction(context, other, const Shut());
    await tester.pumpAndSettle();
    expect(find.text('Close Gate 2?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Close'));
    await tester.pumpAndSettle();
    expect(await result, isTrue);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('confirmSubject with needed false returns true, no dialog', (
    tester,
  ) async {
    await pumpHost(tester);
    final result = await confirmSubject(
      context,
      key: ('scene', 1),
      needed: false,
      verb: 'Run',
      caption: 'Evening',
    );
    expect(result, isTrue);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('confirmSubject asks "<verb> <caption>?" and blocks a repeat', (
    tester,
  ) async {
    await pumpHost(tester);
    bool? first;
    Future<bool> ask() => confirmSubject(
      context,
      key: ('scene', 1),
      needed: true,
      verb: 'Run',
      caption: 'Evening',
    );
    ask().then((v) => first = v);
    await tester.pumpAndSettle();
    expect(find.text('Run Evening?'), findsOneWidget);
    expect(await ask(), isFalse);
    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Run'));
    await tester.pumpAndSettle();
    expect(first, isTrue);
  });

  testWidgets('confirmSubject shows the message under the title', (
    tester,
  ) async {
    await pumpHost(tester);
    confirmSubject(
      context,
      key: ('schedule', 1),
      needed: true,
      verb: 'Turn on',
      caption: 'Night',
      message: 'm',
    );
    await tester.pumpAndSettle();
    expect(find.text('Turn on Night?'), findsOneWidget);
    expect(find.text('m'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('without a message the dialog has no content line', (
    tester,
  ) async {
    await pumpHost(tester);
    confirmSubject(
      context,
      key: ('schedule', 2),
      needed: true,
      verb: 'Run',
      caption: 'Night',
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<AlertDialog>(find.byType(AlertDialog)).content,
      isNull,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });

  testWidgets('a channel and a group with the same id each get a dialog', (
    tester,
  ) async {
    await pumpHost(tester);
    confirmSubject(
      context,
      key: ('channel', 5),
      needed: true,
      verb: 'Open',
      caption: 'A',
    );
    await tester.pumpAndSettle();
    confirmSubject(
      context,
      key: ('group', 5),
      needed: true,
      verb: 'Open',
      caption: 'B',
    );
    await tester.pumpAndSettle();
    expect(find.text('Open A?'), findsOneWidget);
    expect(find.text('Open B?'), findsOneWidget);
    await tester.tap(find.text('Cancel').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });
}
