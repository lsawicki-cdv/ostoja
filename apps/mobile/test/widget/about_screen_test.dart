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

    expect(find.text('ostoja'), findsOneWidget);
    expect(find.text('Version $appVersion'), findsOneWidget);
    expect(find.text('Licence: GPL-3.0-or-later'), findsOneWidget);
    expect(find.textContaining('AC SOFTWARE SP. Z O.O.'), findsOneWidget);
  });

  testWidgets('shows the logo with a 40 dp mark and one label', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AboutScreen()));

    expect(find.bySemanticsLabel('Ostoja'), findsOneWidget);
    expect(tester.getSize(find.byType(Image)).width, 40);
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

  test('registers one licence for each bundled font', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);

    registerFontLicence();
    final entries = await LicenseRegistry.licenses.toList();
    final texts = {
      for (final entry in entries)
        entry.packages.single: entry.paragraphs.map((p) => p.text).join('\n'),
    };

    expect(entries, hasLength(3));
    expect(texts.keys, {'Roboto', 'Inter', 'Space Grotesk'});
    expect(texts['Roboto'], contains('Apache License'));
    expect(texts['Roboto'], contains('Version 2.0, January 2004'));
    for (final font in ['Inter', 'Space Grotesk']) {
      expect(texts[font], contains('SIL OPEN FONT LICENSE'), reason: font);
      expect(texts[font], contains('The $font Project Authors'), reason: font);
      expect(texts[font], isNot(contains('\r')), reason: font);
    }
  });
}
