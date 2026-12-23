import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/config/app_version.dart';
import 'package:ostoja_mobile/entry/flutter/about/about_screen.dart';
import 'package:ostoja_mobile/entry/flutter/about/font_licence.dart';

const _address = 'https://github.com/lsawicki-cdv/ostoja';

class _Pushes extends NavigatorObserver {
  var count = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;
}

void main() {
  testWidgets('shows the name, version, licence and credit', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.text('Ostoja'), findsOneWidget);
    expect(find.text('Version $appVersion'), findsOneWidget);
    expect(find.text('Licence: GPL-3.0-or-later'), findsOneWidget);
    expect(find.textContaining('AC SOFTWARE SP. Z O.O.'), findsOneWidget);
  });

  testWidgets('the repository address is selectable and opens nothing', (
    tester,
  ) async {
    final pushes = _Pushes();
    await tester.pumpWidget(
      MaterialApp(navigatorObservers: [pushes], home: const AboutScreen()),
    );
    final address = find.text(_address);
    expect(
      find.ancestor(of: address, matching: find.byType(SelectionArea)),
      findsOneWidget,
    );

    await tester.tap(address);
    await tester.pumpAndSettle();

    expect(pushes.count, 1); // the home route only
  });

  testWidgets('opens the licence page with the name and version', (
    tester,
  ) async {
    LicenseRegistry.reset();
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    await tester.tap(find.text('Open-source licences'));
    await tester.pumpAndSettle();

    final page = tester.widget<LicensePage>(find.byType(LicensePage));
    expect(page.applicationName, 'Ostoja');
    expect(page.applicationVersion, appVersion);
  });

  test('registers the Apache licence of Roboto', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);

    registerFontLicence();
    final entry = (await LicenseRegistry.licenses.toList()).single;

    expect(entry.packages, ['Roboto']);
    final text = entry.paragraphs.map((p) => p.text).join('\n');
    expect(text, contains('Apache License'));
    expect(text, contains('Version 2.0, January 2004'));
  });
}
