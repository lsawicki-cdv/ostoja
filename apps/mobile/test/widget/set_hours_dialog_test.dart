import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/thermostat/set_hours_dialog.dart';
import 'package:ostoja_mobile/entry/flutter/ui/theme.dart';

void main() {
  SetHoursChoice? result;

  Future<void> pump(
    WidgetTester tester, {
    Set<int> days = const {},
    int program = 1,
    Size size = const Size(360, 800),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    result = null;
    await tester.pumpWidget(
      MaterialApp(
        theme: ostojaTheme(Brightness.light),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async => result = await showDialog<SetHoursChoice>(
              context: context,
              builder: (_) => SetHoursDialog(
                days: days,
                programs: const [1, 2],
                program: program,
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  final apply = find.byKey(const Key('hours-apply'));
  bool applyEnabled(WidgetTester tester) =>
      tester.widget<TextButton>(apply).onPressed != null;
  Finder chip(int day) => find.byKey(Key('hours-day-$day'));
  int value(WidgetTester tester, String key) =>
      tester.widget<DropdownButton<int>>(find.byKey(Key(key))).value!;

  testWidgets('starts with no day, 00:00 to 01:00 and the brush', (
    tester,
  ) async {
    await pump(tester, program: 2);
    for (var d = 0; d < 7; d++) {
      expect(tester.widget<FilterChip>(chip(d)).selected, isFalse);
    }
    expect(value(tester, 'hours-from'), 0);
    expect(value(tester, 'hours-to'), 4);
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const Key('hours-program-2')))
          .selected,
      isTrue,
    );
    expect(applyEnabled(tester), isFalse);
  });

  testWidgets('a given day starts selected', (tester) async {
    await pump(tester, days: {3});
    expect(tester.widget<FilterChip>(chip(3)).selected, isTrue);
    expect(applyEnabled(tester), isTrue);
  });

  testWidgets('the day chips take two rows at 360 dp', (tester) async {
    await pump(tester);
    final tops = {
      for (var d = 0; d < 7; d++) tester.getTopLeft(chip(d)).dy.round(),
    };
    expect(tops, hasLength(2));
  });

  testWidgets('Apply needs a day and To after From', (tester) async {
    await pump(tester);
    await tester.tap(chip(0));
    await tester.pump();
    expect(applyEnabled(tester), isTrue);
    await tester.tap(find.byKey(const Key('hours-to-down')));
    await tester.pump();
    expect(value(tester, 'hours-to'), 3);
    await tester.tap(find.byKey(const Key('hours-from-up')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('hours-from-up')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('hours-from-up')));
    await tester.pump();
    expect(value(tester, 'hours-from'), 3);
    expect(applyEnabled(tester), isFalse);
    await tester.tap(chip(0));
    await tester.pump();
    expect(applyEnabled(tester), isFalse);
  });

  testWidgets('the steppers stop at 00:00 and 24:00', (tester) async {
    await pump(tester, days: {0});
    await tester.tap(find.byKey(const Key('hours-from-down')));
    await tester.pump();
    expect(value(tester, 'hours-from'), 0);
    for (var i = 0; i < 100; i++) {
      await tester.tap(find.byKey(const Key('hours-to-up')));
      await tester.pump();
    }
    expect(value(tester, 'hours-to'), 96);
  });

  testWidgets('Apply returns the days, quarters and program', (tester) async {
    await pump(tester);
    await tester.tap(chip(1));
    await tester.tap(chip(4));
    await tester.tap(find.byKey(const Key('hours-program-2')));
    await tester.tap(find.byKey(const Key('hours-to-up')));
    await tester.pump();
    await tester.tap(apply);
    await tester.pumpAndSettle();
    expect(result!.days, {1, 4});
    expect(result!.from, 0);
    expect(result!.to, 5);
    expect(result!.program, 2);
  });

  testWidgets('a time can be picked from the dropdown', (tester) async {
    await pump(tester, days: {0});
    await tester.tap(find.byKey(const Key('hours-from')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('00:30').last);
    await tester.pumpAndSettle();
    expect(value(tester, 'hours-from'), 2);
  });

  testWidgets('Cancel returns nothing', (tester) async {
    await pump(tester, days: {0});
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });
}
