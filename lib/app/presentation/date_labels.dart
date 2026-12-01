/// Human-friendly date and time labels.
///
/// All functions take an optional [now] so they can be tested
/// deterministically. Inputs are converted to local time first.
library;

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = [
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

/// "Today", "Tomorrow", "Yesterday", "Thu 5 Nov", or "Thu 5 Nov 2025" when
/// the year differs from [now].
String friendlyDay(DateTime date, {DateTime? now}) {
  final local = date.toLocal();
  final reference = (now ?? DateTime.now()).toLocal();
  final day = DateTime(local.year, local.month, local.day);
  final today = DateTime(reference.year, reference.month, reference.day);
  final difference = day.difference(today).inDays;
  if (difference == 0) return 'Today';
  if (difference == 1) return 'Tomorrow';
  if (difference == -1) return 'Yesterday';
  final base =
      '${_weekdays[local.weekday - 1]} ${local.day} ${_months[local.month - 1]}';
  return local.year == reference.year ? base : '$base ${local.year}';
}

/// "4:05 pm" style 12-hour time.
String friendlyTime(DateTime date) {
  final local = date.toLocal();
  final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
  final minute = local.minute.toString().padLeft(2, '0');
  final period = local.hour < 12 ? 'am' : 'pm';
  return '$hour12:$minute $period';
}

/// "Today, 4:05 pm" or "Thu 5 Nov, 9:30 am".
String friendlyDateTime(DateTime date, {DateTime? now}) =>
    '${friendlyDay(date, now: now)}, ${friendlyTime(date)}';

/// "Just now", "5 min ago", "3 h ago", "Yesterday", or a friendly day.
String friendlyAgo(DateTime date, {DateTime? now}) {
  final reference = now ?? DateTime.now();
  final elapsed = reference.difference(date);
  if (elapsed.isNegative || elapsed.inMinutes < 1) return 'Just now';
  if (elapsed.inMinutes < 60) return '${elapsed.inMinutes} min ago';
  if (elapsed.inHours < 24 && friendlyDay(date, now: reference) == 'Today') {
    return '${elapsed.inHours} h ago';
  }
  return friendlyDay(date, now: reference);
}
