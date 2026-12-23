import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/management/manage_screen.dart';

void main() {
  const titles = [
    'Devices',
    'Locations',
    'Client apps',
    'Access identifiers',
    'Notifications',
    'Account',
    'Settings',
    'About',
  ];

  late List<ManageEntry> opened;
  late int signOuts;

  Future<void> pump(WidgetTester tester) async {
    opened = [];
    signOuts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: ManageScreen(onOpen: opened.add, onSignOut: () => signOuts++),
      ),
    );
  }

  testWidgets('lists the eight rows in order, each with an icon', (
    tester,
  ) async {
    await pump(tester);
    final rows = tester.widgetList<ListTile>(find.byType(ListTile)).toList();
    expect([for (final row in rows) (row.title! as Text).data], titles);
    expect(rows.every((row) => row.leading is Icon), isTrue);
  });

  testWidgets('a row opens its own entry', (tester) async {
    await pump(tester);
    for (final title in titles) {
      await tester.tap(find.widgetWithText(ListTile, title));
    }
    expect(opened, ManageEntry.values);
  });

  testWidgets('has Sign out in the app bar', (tester) async {
    await pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(AppBar),
        matching: find.byTooltip('Sign out'),
      ),
    );
    expect(signOuts, 1);
  });
}
