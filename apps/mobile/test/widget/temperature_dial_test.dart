import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/ui/temperature_dial.dart';

const _range = (min: 5.0, max: 30.0);

Widget _dial({
  double? target = 21,
  double? current = 19.5,
  bool enabled = true,
  required List<double> calls,
}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 300,
        height: 300,
        child: TemperatureDial(
          target: target,
          range: _range,
          current: current,
          enabled: enabled,
          onChanged: calls.add,
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('shows the target and the current temperature', (tester) async {
    await tester.pumpWidget(_dial(calls: []));
    expect(find.text('Target 21.0 °C'), findsOneWidget);
    expect(find.text('Current 19.5 °C'), findsOneWidget);
  });

  testWidgets('shows "no target set" without a target', (tester) async {
    await tester.pumpWidget(_dial(target: null, calls: []));
    expect(find.text('no target set'), findsOneWidget);
  });

  testWidgets('a tap on the arc reports the snapped value', (tester) async {
    final calls = <double>[];
    await tester.pumpWidget(_dial(calls: calls));
    final c = tester.getCenter(find.byType(TemperatureDial));
    // Straight up is the middle of the arc: 17.5 degrees.
    await tester.tapAt(c + const Offset(0, -130));
    expect(calls, [17.5]);
  });

  testWidgets('a drag reports only snapped values inside the range', (
    tester,
  ) async {
    final calls = <double>[];
    await tester.pumpWidget(_dial(calls: calls));
    final c = tester.getCenter(find.byType(TemperatureDial));
    final g = await tester.startGesture(c + const Offset(-130, 0));
    await g.moveTo(c + const Offset(0, -130));
    await g.moveTo(c + const Offset(130, 0));
    await g.up();
    expect(calls, isNotEmpty);
    expect(calls.last, closeTo(30 - 25 * (45 / 270), 0.5));
    for (final v in calls) {
      expect(v * 2, (v * 2).roundToDouble());
      expect(v, inInclusiveRange(5, 30));
    }
  });

  testWidgets('a disabled dial has no gestures', (tester) async {
    final calls = <double>[];
    await tester.pumpWidget(_dial(enabled: false, calls: calls));
    final c = tester.getCenter(find.byType(TemperatureDial));
    await tester.tapAt(c + const Offset(0, -130));
    await tester.dragFrom(c + const Offset(-130, 0), const Offset(130, -130));
    expect(calls, isEmpty);
  });

  testWidgets('a dial without a target has no gestures', (tester) async {
    final calls = <double>[];
    await tester.pumpWidget(_dial(target: null, calls: calls));
    final c = tester.getCenter(find.byType(TemperatureDial));
    await tester.tapAt(c + const Offset(0, -130));
    expect(calls, isEmpty);
  });

  testWidgets('is a slider with value and 0.1 degree actions', (tester) async {
    final handle = tester.ensureSemantics();
    final calls = <double>[];
    await tester.pumpWidget(_dial(calls: calls));
    final node = tester.getSemantics(find.byType(TemperatureDial));
    final data = node.getSemanticsData();
    expect(data.flagsCollection.isSlider, isTrue);
    expect(data.value, 'Target 21.0 °C');
    expect(data.increasedValue, 'Target 21.1 °C');
    expect(data.decreasedValue, 'Target 20.9 °C');
    tester.semantics.performAction(
      find.semantics.byValue('Target 21.0 °C'),
      SemanticsAction.increase,
    );
    tester.semantics.performAction(
      find.semantics.byValue('Target 21.0 °C'),
      SemanticsAction.decrease,
    );
    expect(calls, [21.1, 20.9]);
    handle.dispose();
  });

  testWidgets('a disabled dial offers no semantics actions', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_dial(enabled: false, calls: []));
    final data = tester
        .getSemantics(find.byType(TemperatureDial))
        .getSemanticsData();
    expect(data.hasAction(SemanticsAction.increase), isFalse);
    expect(data.hasAction(SemanticsAction.decrease), isFalse);
    handle.dispose();
  });

  testWidgets('a disabled dial with a target is a read-only value', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_dial(enabled: false, calls: []));
    final data = tester
        .getSemantics(find.byType(TemperatureDial))
        .getSemanticsData();
    expect(data.flagsCollection.isSlider, isFalse);
    expect(data.flagsCollection.isEnabled.name, 'isFalse');
    expect(data.label, 'Target 21.0 °C');
    expect(data.increasedValue, isEmpty);
    expect(data.decreasedValue, isEmpty);
    handle.dispose();
  });

  testWidgets('a dial without a target is a read-only value', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(_dial(target: null, calls: []));
    final data = tester
        .getSemantics(find.byType(TemperatureDial))
        .getSemanticsData();
    expect(data.flagsCollection.isSlider, isFalse);
    expect(data.flagsCollection.isEnabled.name, 'isFalse');
    expect(data.label, 'no target set');
    expect(data.increasedValue, isEmpty);
    handle.dispose();
  });
}
