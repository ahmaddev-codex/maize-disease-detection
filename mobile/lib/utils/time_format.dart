import 'package:intl/intl.dart';

// Scan timestamps are stored in UTC. Screens rendered them raw, so a 00:30 scan
// in Lagos showed as 23:30 the day before (T17). Convert here, in one place.

/// Calendar days between [timestamp] and now, in the device timezone.
int daysAgo(DateTime timestamp, {DateTime? now}) {
  final t = timestamp.toLocal();
  final n = (now ?? DateTime.now()).toLocal();
  // UTC dates, so a clock change cannot make a day 23 hours long.
  return DateTime.utc(n.year, n.month, n.day)
      .difference(DateTime.utc(t.year, t.month, t.day))
      .inDays;
}

/// "today", "yesterday", or "11 Sep" in the device timezone.
String friendlyDay(DateTime timestamp, {DateTime? now}) {
  return switch (daysAgo(timestamp, now: now)) {
    0 => 'today',
    1 => 'yesterday',
    _ => DateFormat('d MMM').format(timestamp.toLocal()),
  };
}
