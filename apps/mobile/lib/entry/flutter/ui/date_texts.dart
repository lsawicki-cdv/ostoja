import '../channel_texts.dart';

const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const monthNames = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];

/// "23 Dec 2026 07:30" in the phone's local time.
String dateTimeText(DateTime date) {
  final d = date.toLocal();
  return '${d.day} ${monthNames[d.month - 1]} ${d.year} '
      '${clockText(d.hour * 60 + d.minute)}';
}
