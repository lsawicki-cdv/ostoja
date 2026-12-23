import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/account_details.dart';
import 'package:ostoja_mobile/domain/entities/channel_function.dart';
import 'package:ostoja_mobile/domain/entities/cloud_notification.dart';
import 'package:ostoja_mobile/domain/entities/device.dart';
import 'package:ostoja_mobile/domain/entities/linked_item.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/error_banner.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_detail_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_views.dart';

const _boiler = Device(
  id: 1,
  enabled: true,
  comment: 'Boiler room',
  name: 'SONOFF',
  connected: true,
  location: LinkedItem(id: 7, caption: 'Basement'),
  channels: [
    LinkedChannel(
      id: 11,
      function: ChannelFunction.powerSwitch,
      caption: 'Pump',
    ),
  ],
);

const _minute = Duration(seconds: 60);
const _gone = 'This item is no longer in the account.';

void main() {
  late List<Device> devices;
  late int loads;
  late DomainError? error;
  late Completer<void>? gate;
  late List<ManageLink> opened;

  setUp(() {
    devices = const [_boiler];
    loads = 0;
    error = null;
    gate = null;
    opened = [];
  });

  Future<List<Device>> load() async {
    loads++;
    await gate?.future;
    if (error case final e?) throw e;
    return devices;
  }

  Widget screen({
    List<Device>? initial,
    RouteObserver<ModalRoute<void>>? observer,
  }) => ManageDetailScreen<Device>(
    view: devicesView,
    load: load,
    onUnauthorized: (_) {},
    routeObserver: observer,
    id: 1,
    initial: initial,
    onOpenLink: opened.add,
  );

  Future<void> show(WidgetTester tester, Widget home, {Size? size}) async {
    if (size != null) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(MaterialApp(home: home));
    await tester.pump();
  }

  double top(WidgetTester t, String text) => t.getTopLeft(find.text(text)).dy;

  testWidgets('the name, the rows and the sections', (tester) async {
    await show(tester, screen());
    expect(find.text('Boiler room'), findsOneWidget);
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Device name'), findsOneWidget);
    expect(find.text('SONOFF'), findsOneWidget);
    expect(find.text('Last connected'), findsOneWidget);
    expect(find.text('never'), findsOneWidget);
    expect(find.text('IP address'), findsNothing);
    final order = [
      'Boiler room',
      'Status',
      'Device name',
      'Location',
      'Basement',
      'Channels',
      'Pump',
    ];
    final tops = [for (final text in order) top(tester, text)];
    expect(tops, [...tops]..sort());
  });

  testWidgets('a link opens, a channel is not a button', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, screen());
    await tester.tap(find.text('Basement'));
    expect(opened.single.kind, ManageKind.location);
    expect(opened.single.id, 7);

    await tester.tap(find.text('Pump'));
    expect(opened, hasLength(1));
    expect(
      tester.getSemantics(find.text('Basement')),
      isSemantics(isButton: true, hasTapAction: true),
    );
    expect(
      tester.getSemantics(find.text('Pump')),
      isSemantics(isButton: false, hasTapAction: false),
    );
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a label is read with its value', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(tester, screen());
    expect(
      tester.getSemantics(find.text('Connected')).label,
      'Status\nConnected',
    );
    semantics.dispose();
  });

  testWidgets('with initial items the item shows at once', (tester) async {
    gate = Completer();
    await tester.pumpWidget(MaterialApp(home: screen(initial: [_boiler])));
    expect(find.text('Boiler room'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(loads, 1);
    gate!.complete();
  });

  testWidgets('without initial items a spinner, then the item', (tester) async {
    gate = Completer();
    await show(tester, screen());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text(_gone), findsNothing);
    gate!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.text('Boiler room'), findsOneWidget);
  });

  testWidgets('a failed first load shows only the banner', (tester) async {
    error = const NotReachable('down');
    await show(tester, screen());
    expect(find.byType(ErrorBanner), findsOneWidget);
    expect(find.text(cannotReachBanner), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(_gone), findsNothing);

    error = null;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorBanner), findsNothing);
    expect(find.text('Boiler room'), findsOneWidget);
  });

  testWidgets('an item is gone only after a load that succeeded', (
    tester,
  ) async {
    error = const NotReachable('down');
    await show(tester, screen(initial: const []));
    expect(find.text(_gone), findsNothing);

    error = null;
    devices = const [];
    await tester.pump(_minute);
    await tester.pump();
    expect(find.text(_gone), findsOneWidget);
  });

  testWidgets('a change at the cloud shows on screen', (tester) async {
    await show(tester, screen(initial: const [_boiler]));
    devices = const [
      Device(id: 1, enabled: true, comment: 'Cellar', connected: false),
    ];
    await tester.pump(_minute);
    await tester.pump();
    expect(find.text('Cellar'), findsOneWidget);
    expect(find.text('Not connected'), findsOneWidget);
    expect(find.text('Boiler room'), findsNothing);
  });

  testWidgets('a pull loads once, also when the item is gone', (tester) async {
    devices = const [];
    await show(tester, screen());
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(loads, 2);
  });

  testWidgets('a name that is already the first row shows once', (
    tester,
  ) async {
    await show(
      tester,
      ManageDetailScreen<AccountDetails>(
        view: accountView,
        load: () async => const [AccountDetails(email: 'a@example.test')],
        onUnauthorized: (_) {},
        id: 0,
        onOpenLink: opened.add,
      ),
    );
    expect(find.text('a@example.test'), findsOneWidget);
    expect(find.text('Email'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: ManageDetailScreen<CloudNotification>(
          key: const Key('notification'),
          view: notificationsView,
          load: () async => const [CloudNotification(id: 3, body: 'Flooded')],
          onUnauthorized: (_) {},
          id: 3,
          onOpenLink: opened.add,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Flooded'), findsOneWidget);
  });

  testWidgets('content is 720 dp wide in a wide window', (tester) async {
    await show(tester, screen(), size: const Size(1600, 800));
    final row = find.byType(ListTile).first;
    expect(tester.getSize(row).width, 720);
    expect(tester.getCenter(row).dx, 800);
  });

  testWidgets('a covered screen stops polling and loads again on top', (
    tester,
  ) async {
    final observer = RouteObserver<ModalRoute<void>>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [observer],
        home: screen(observer: observer),
      ),
    );
    await tester.pump();
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const Text('over')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(_minute * 3);
    expect(loads, 1);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(loads, 2);
  });

  testWidgets('a closed screen disposes its controller', (tester) async {
    await show(tester, screen());
    await tester.pumpWidget(const SizedBox());
    await tester.pump(_minute * 3);
    expect(loads, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long texts wrap and markup shows as typed', (tester) async {
    const name = '<b>A very long device name that cannot fit on one line</b>';
    final long = 'y' * 200;
    devices = [
      Device(
        id: 1,
        enabled: true,
        comment: name,
        name: long,
        location: LinkedItem(id: 7, caption: long),
        channels: const [
          LinkedChannel(
            id: 11,
            function: ChannelFunction.powerSwitch,
            caption: name,
          ),
        ],
      ),
    ];
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await show(tester, screen(), size: const Size(320, 6000));
    expect(tester.takeException(), isNull);
    expect(find.text(name), findsNWidgets(2));
    expect(tester.getSize(find.text(name).first).height, greaterThan(80));
  });
}
