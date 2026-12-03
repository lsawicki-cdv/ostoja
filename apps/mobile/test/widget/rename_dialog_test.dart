import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/domain/errors/errors.dart';
import 'package:ostoja_mobile/entry/flutter/ui/rename_dialog.dart';
import 'package:ostoja_mobile/use_cases/rename_channel.dart';

void main() {
  late List<String> saved;
  late Future<void> Function(String) onSave;
  late bool closed;

  Future<void> pump(WidgetTester tester) async {
    closed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) =>
                  RenameDialog(caption: 'Lamp', onSave: (c) => onSave(c)),
            ).then((_) => closed = true),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  setUp(() {
    saved = [];
    onSave = (c) async => saved.add(c);
  });

  Finder save() => find.widgetWithText(TextButton, 'Save');
  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextField), text);
    await tester.pump();
  }

  bool saveEnabled(WidgetTester tester) =>
      tester.widget<TextButton>(save()).onPressed != null;

  testWidgets('is prefilled and Save is disabled while unchanged', (
    tester,
  ) async {
    await pump(tester);
    expect(find.text('Lamp'), findsOneWidget);
    expect(saveEnabled(tester), isFalse);
  });

  testWidgets('Save is disabled for blank and for over 100 code points', (
    tester,
  ) async {
    await pump(tester);
    await type(tester, '   ');
    expect(saveEnabled(tester), isFalse);
    // maxLength stops typing; set the value past it directly.
    tester.widget<TextField>(find.byType(TextField)).controller!.text =
        'a' * (RenameChannel.maxLength + 1);
    await tester.pump();
    expect(saveEnabled(tester), isFalse);
    await type(tester, 'a' * RenameChannel.maxLength);
    expect(saveEnabled(tester), isTrue);
  });

  testWidgets('Save sends the trimmed text and closes', (tester) async {
    await pump(tester);
    await type(tester, '  Desk ');
    await tester.tap(save());
    await tester.pumpAndSettle();
    expect(saved, ['Desk']);
    expect(closed, isTrue);
  });

  testWidgets('shows progress with both buttons disabled while saving', (
    tester,
  ) async {
    final gate = Completer<void>();
    onSave = (_) => gate.future;
    await pump(tester);
    await type(tester, 'Desk');
    await tester.tap(save());
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(saveEnabled(tester), isFalse);
    expect(
      tester
          .widget<TextButton>(find.widgetWithText(TextButton, 'Cancel'))
          .onPressed,
      isNull,
    );
    gate.complete();
    await tester.pumpAndSettle();
    expect(closed, isTrue);
  });

  final errors = <String, (Object, String)>{
    'ActionRejected': (const ActionRejected('Nope'), 'Nope'),
    'NotReachable': (const NotReachable('Offline'), 'Offline'),
    'ServerError': (const ServerError('Broken'), 'Broken'),
    'Conflict': (const Conflict('x'), 'The cloud rejected the change.'),
    'InvalidCaption': (const InvalidCaption(), 'Use 1 to 100 characters.'),
  };
  for (final MapEntry(key: name, value: (error, text)) in errors.entries) {
    testWidgets('$name shows under the field and keeps the dialog', (
      tester,
    ) async {
      onSave = (_) async => throw error;
      await pump(tester);
      await type(tester, 'Desk');
      await tester.tap(save());
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(saveEnabled(tester), isTrue);
    });
  }

  testWidgets('Unauthorized closes the dialog', (tester) async {
    onSave = (_) async => throw const Unauthorized('x');
    await pump(tester);
    await type(tester, 'Desk');
    await tester.tap(save());
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(closed, isTrue);
  });
}
