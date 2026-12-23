import 'package:flutter_test/flutter_test.dart';
import 'package:ostoja_mobile/entry/flutter/ui/date_texts.dart';

void main() {
  test('a date reads with the day, month, year and time', () {
    expect(dateTimeText(DateTime(2026, 12, 23, 7, 30)), '23 Dec 2026 07:30');
    expect(dateTimeText(DateTime(2027, 1, 5, 0, 4)), '5 Jan 2027 00:04');
  });

  test('a UTC instant is shown in local time', () {
    final local = DateTime(2026, 6, 1, 18, 5);

    expect(dateTimeText(local.toUtc()), '1 Jun 2026 18:05');
  });

  test('weekday and month names start at Monday and January', () {
    expect(weekdayNames, ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']);
    expect(monthNames, hasLength(12));
    expect((monthNames.first, monthNames.last), ('Jan', 'Dec'));
  });
}
