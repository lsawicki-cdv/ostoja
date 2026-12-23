import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/entities/device.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/channel_texts.dart';
import 'package:ostoja_mobile/entry/flutter/error_banner.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_list_screen.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_views.dart';

const _devices = [
  Device(id: 1, enabled: true, comment: 'Boiler room', connected: true),
  Device(id: 2, enabled: false, name: 'SONOFF'),
  Device(id: 3, enabled: true),
];

const _minute = Duration(seconds: 60);

void main() {
  late List<Device> devices;
  late int loads;
  late DomainError? error;
  late Completer<void>? gate;
  late List<(Device, List<Device>)> opened;
  late List<String> refused;

  setUp(() {
    devices = _devices;
    loads = 0;
    error = null;
    gate = null;
    opened = [];
    refused = [];
  });

  Future<List<Device>> load() async {
    loads++;
    await gate?.future;
    if (error case final e?) throw e;
    return devices;
  }

  Widget screen([RouteObserver<ModalRoute<void>>? observer]) =>
      ManageListScreen<Device>(
        view: devicesView,
        load: load,
        onUnauthorized: refused.add,
        routeObserver: observer,
        onOpen: (item, items) => opened.add((item, items)),
      );

  Future<void> show(WidgetTester tester, {Size? size}) async {
    if (size != null) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }
    await tester.pumpWidget(MaterialApp(home: screen()));
    await tester.pump();
  }

  testWidgets('a spinner, then rows with icon, name, status and arrow', (
    tester,
  ) async {
    gate = Completer();
    await show(tester);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate!.complete();
    await tester.pump();
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Devices'), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(3));
    expect(find.byIcon(devicesView.icon), findsNWidgets(3));
    expect(find.byIcon(Icons.chevron_right), findsNWidgets(3));
    expect(find.text('Boiler room'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Off in Supla'), findsOneWidget);
    // No status, no second line.
    final unnamed = tester.widget<ListTile>(
      find.widgetWithText(ListTile, 'Unnamed device'),
    );
    expect(unnamed.subtitle, isNull);
  });

  testWidgets('a tap opens the item with the loaded list', (tester) async {
    await show(tester);
    await tester.tap(find.text('SONOFF'));
    expect(opened.single.$1.id, 2);
    expect(opened.single.$2, same(devices));
  });

  testWidgets('an empty list shows the sentence', (tester) async {
    devices = [];
    await show(tester);
    expect(find.text('No devices in the account.'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('a failed refresh shows the banner and keeps the rows', (
    tester,
  ) async {
    await show(tester);
    error = const NotReachable('down');
    await tester.pump(_minute);
    await tester.pump();
    expect(find.byType(ErrorBanner), findsOneWidget);
    expect(find.text(cannotReachBanner), findsOneWidget);
    expect(find.byType(ListTile), findsNWidgets(3));
  });

  testWidgets('a failed first load shows only the banner', (tester) async {
    error = const NotReachable('down');
    await show(tester);
    expect(find.byType(ErrorBanner), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('No devices in the account.'), findsNothing);
  });

  testWidgets('a refused token is reported', (tester) async {
    error = const Unauthorized('refused');
    await show(tester);
    expect(refused, ['refused']);
  });

  for (final (label, list) in [('a list', _devices), ('an empty one', [])]) {
    testWidgets('the button and a pull each load once, on $label', (
      tester,
    ) async {
      devices = list.cast<Device>();
      await show(tester);
      expect(loads, 1);

      await tester.tap(find.byTooltip('Refresh'));
      await tester.pumpAndSettle();
      expect(loads, 2);

      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(loads, 3);
    });
  }

  for (final width in [840.0, 1600.0]) {
    testWidgets('rows are 720 dp wide and centred at $width dp', (
      tester,
    ) async {
      await show(tester, size: Size(width, 800));
      final row = find.byType(ListTile).first;
      expect(tester.getSize(row).width, 720);
      expect(tester.getCenter(row).dx, width / 2);
    });
  }

  testWidgets('rows fill a narrow window', (tester) async {
    await show(tester, size: const Size(839, 800));
    expect(tester.getSize(find.byType(ListTile).first).width, 839);
  });

  testWidgets('a covered screen stops polling and loads again on top', (
    tester,
  ) async {
    final observer = RouteObserver<ModalRoute<void>>();
    await tester.pumpWidget(
      MaterialApp(navigatorObservers: [observer], home: screen(observer)),
    );
    await tester.pump();
    expect(loads, 1);
    await tester.pump(_minute);
    expect(loads, 2);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const Text('over')),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(_minute * 3);
    expect(loads, 2);

    navigator.pop();
    await tester.pumpAndSettle();
    expect(loads, 3);
  });

  testWidgets('a paused app stops polling', (tester) async {
    await show(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(_minute * 3);
    expect(loads, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(loads, 2);
  });

  testWidgets('a closed screen disposes its controller', (tester) async {
    await show(tester);
    gate = Completer();
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpWidget(const SizedBox());
    // A load that ends now must not notify, and no other one may start.
    gate!.complete();
    await tester.pump(_minute * 3);
    expect(loads, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('long texts wrap and markup shows as typed', (tester) async {
    const name = '<b>A very long device name that cannot fit on one line</b>';
    devices = [
      const Device(id: 1, enabled: true, comment: name, connected: false),
      Device(id: 2, enabled: true, comment: 'x' * 200),
    ];
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await show(tester, size: const Size(320, 4000));
    expect(tester.takeException(), isNull);
    expect(find.text(name), findsOneWidget);
    expect(tester.getSize(find.text(name)).height, greaterThan(80));
  });
}
