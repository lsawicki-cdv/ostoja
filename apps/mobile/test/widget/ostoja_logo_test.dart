import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/ui/ostoja_logo.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';

import '../app_fonts.dart';

final _image = find.byType(Image);
final _word = find.text('ostoja');
final _clearSpace = find
    .ancestor(of: _image, matching: find.byType(Padding))
    .first;

Future<void> _pump(
  WidgetTester tester,
  OstojaLogo logo, {
  Brightness brightness = Brightness.light,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ostojaTheme(brightness),
      home: Scaffold(body: Center(child: logo)),
    ),
  );
  // A change of theme is animated.
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('stacked puts the wordmark under a 72 dp mark', (tester) async {
    await _pump(tester, const OstojaLogo());

    expect(tester.getSize(_image).width, 72);
    expect(
      tester.getTopLeft(_word).dy,
      greaterThan(tester.getBottomLeft(_image).dy),
    );
    expect(tester.getCenter(_word).dx, tester.getCenter(_image).dx);
  });

  testWidgets('row puts the wordmark beside a 40 dp mark', (tester) async {
    await _pump(tester, const OstojaLogo.row());

    expect(tester.getSize(_image).width, 40);
    expect(
      tester.getTopLeft(_word).dx,
      greaterThan(tester.getTopRight(_image).dx),
    );
    expect(tester.getCenter(_word).dy, tester.getCenter(_image).dy);
  });

  testWidgets('the mark and the text colour follow the theme', (tester) async {
    for (final (brightness, asset, colour) in [
      (Brightness.light, 'assets/branding/mark.png', ostojaGreen),
      (Brightness.dark, 'assets/branding/mark_reversed.png', Colors.white),
    ]) {
      await _pump(tester, const OstojaLogo(), brightness: brightness);

      final image = tester.widget<Image>(_image);
      expect((image.image as AssetImage).assetName, asset);
      expect(tester.widget<Text>(_word).style!.color, colour);
      // A missing asset is reported as a test failure.
      await tester.runAsync(
        () => precacheImage(image.image, tester.element(_image)),
      );
    }
  });

  testWidgets('the wordmark is Space Grotesk 700 from the headline styles', (
    tester,
  ) async {
    final text = ostojaTheme(Brightness.light).textTheme;
    for (final (logo, base) in [
      (const OstojaLogo(), text.headlineMedium!),
      (const OstojaLogo.row(), text.headlineSmall!),
    ]) {
      await _pump(tester, logo);

      final style = tester.renderObject<RenderParagraph>(_word).text.style!;
      expect(style.fontFamily, 'SpaceGrotesk');
      expect(style.fontWeight, FontWeight.w700);
      expect(style.fontFamilyFallback, base.fontFamilyFallback);
      expect(tester.widget<Text>(_word).style!.fontWeight, FontWeight.w700);
    }
  });

  testWidgets('only the wordmark grows with the text size', (tester) async {
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, const OstojaLogo());
    final mark = tester.getSize(_image);
    final word = tester.getSize(_word);

    tester.platformDispatcher.textScaleFactorTestValue = 2;
    await tester.pumpAndSettle();

    expect(tester.getSize(_image), mark);
    expect(tester.getSize(_word).height, greaterThan(word.height * 1.8));
  });

  testWidgets('the space around the mark is a quarter of its width', (
    tester,
  ) async {
    for (final logo in [const OstojaLogo(), const OstojaLogo.row()]) {
      await _pump(tester, logo);

      final mark = tester.getRect(_image);
      expect(tester.getRect(_clearSpace), mark.inflate(mark.width / 4));
    }
  });

  testWidgets('has one screen-reader label', (tester) async {
    await _pump(tester, const OstojaLogo());

    expect(find.bySemanticsLabel('Ostoja'), findsOneWidget);
    expect(find.bySemanticsLabel('ostoja'), findsNothing);
  });

  testWidgets('fits 320 dp at twice the text size', (tester) async {
    await loadAppFonts();
    tester.view
      ..devicePixelRatio = 1
      ..physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    for (final logo in [const OstojaLogo(), const OstojaLogo.row()]) {
      await _pump(tester, logo);

      expect(tester.takeException(), isNull);
      expect(tester.getRect(_word).right, lessThanOrEqualTo(320));
    }
  });
}
