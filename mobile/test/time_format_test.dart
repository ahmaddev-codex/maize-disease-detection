import 'package:flutter_test/flutter_test.dart';
import 'package:maizeguard/utils/time_format.dart';

void main() {
  test('days read as today, yesterday, then a date', () {
    final now = DateTime(2026, 12, 25, 0, 30);
    expect(friendlyDay(DateTime(2026, 12, 25), now: now), 'today');
    expect(friendlyDay(DateTime(2026, 12, 24, 23, 59), now: now), 'yesterday');
    expect(friendlyDay(DateTime(2026, 12, 20), now: now), '20 Dec');
  });

  // T17: scans are stored in UTC and were rendered raw, so a 00:30 scan in
  // Lagos showed as the day before. Only proves the conversion on a machine
  // whose timezone is not UTC.
  test('a stored UTC timestamp is read in local time', () {
    final justAfterMidnight = DateTime(2026, 9, 11, 0, 30);
    expect(
      friendlyDay(justAfterMidnight.toUtc(), now: DateTime(2026, 9, 11, 12)),
      'today',
    );
  });
}
