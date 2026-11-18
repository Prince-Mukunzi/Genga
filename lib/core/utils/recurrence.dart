DateTime occurrenceAt(DateTime start, String recurrence, int step) =>
    switch (recurrence) {
      'daily' => _addDays(start, step),
      'weekly' => _addDays(start, step * 7),
      'monthly' => _addMonths(start, step),
      'yearly' => _addMonths(start, step * 12),
      _ => _addDays(start, step * 30),
    };

DateTime nextOccurrence(DateTime start, String recurrence, {DateTime? after}) {
  final now = after ?? DateTime.now();
  var step = 0;
  var next = start;
  while (!next.isAfter(now)) {
    step++;
    next = occurrenceAt(start, recurrence, step);
  }
  return next;
}

/// Occurrences after the first one (the template itself is already a
/// recorded transaction) whose day falls in [from, to).
List<DateTime> occurrencesBetween(
  DateTime start,
  String recurrence,
  DateTime from,
  DateTime to,
) {
  final result = <DateTime>[];
  final first = dayOf(from);
  for (var step = 1; ; step++) {
    final d = occurrenceAt(start, recurrence, step);
    if (!dayOf(d).isBefore(dayOf(to))) break;
    if (!dayOf(d).isBefore(first)) result.add(d);
  }
  return result;
}

DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

bool sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

DateTime addMonths(DateTime d, int months) => _addMonths(d, months);

DateTime _addDays(DateTime d, int days) =>
    DateTime(d.year, d.month, d.day + days, d.hour, d.minute);

// Clamps to the month's last day so a bill on the 31st stays at month end
// instead of drifting into the next month.
DateTime _addMonths(DateTime d, int months) {
  final firstOfTarget = DateTime(d.year, d.month + months);
  final lastDay = DateTime(firstOfTarget.year, firstOfTarget.month + 1, 0).day;
  final day = d.day > lastDay ? lastDay : d.day;
  return DateTime(
    firstOfTarget.year,
    firstOfTarget.month,
    day,
    d.hour,
    d.minute,
  );
}
