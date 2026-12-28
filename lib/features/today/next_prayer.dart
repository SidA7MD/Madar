import 'package:flutter/foundation.dart';

import '../times/prayer_time.dart';

@immutable
class NextPrayer {
  const NextPrayer({required this.prayer, required this.at, required this.tomorrow});

  final PrayerTime prayer;

  /// Local date and time the prayer starts.
  final DateTime at;

  /// True when every time today has passed and this is tomorrow's first one.
  final bool tomorrow;

  Duration remaining(DateTime now) => at.difference(now);

  @override
  bool operator ==(Object other) =>
      other is NextPrayer && other.prayer == prayer && other.at == at && other.tomorrow == tomorrow;

  @override
  int get hashCode => Object.hash(prayer, at, tomorrow);
}

/// The next prayer is the first time (enabled or not) strictly after [now].
/// After the last time of the day it is tomorrow's earliest time, which is
/// الفجر unless the user added a custom time before it.
///
/// A prayer whose minute has started (now == 5:00:30 for a 5:00 prayer) is
/// no longer "next".
NextPrayer? computeNextPrayer(List<PrayerTime> prayers, DateTime now) {
  if (prayers.isEmpty) return null;
  final sorted = sortedByTime(prayers);
  final today = DateTime(now.year, now.month, now.day);

  for (final p in sorted) {
    final at = _at(today, p.minutes);
    if (at.isAfter(now)) return NextPrayer(prayer: p, at: at, tomorrow: false);
  }
  final first = sorted.first;
  final tomorrow = DateTime(now.year, now.month, now.day + 1);
  return NextPrayer(prayer: first, at: _at(tomorrow, first.minutes), tomorrow: true);
}

/// The most recent time at or before [now], used to show "current".
PrayerTime? computeCurrentPrayer(List<PrayerTime> prayers, DateTime now) {
  if (prayers.isEmpty) return null;
  final sorted = sortedByTime(prayers);
  final nowMin = now.hour * 60 + now.minute;
  PrayerTime? current;
  for (final p in sorted) {
    if (p.minutes <= nowMin) current = p;
  }
  // Before the first time of the day, yesterday's last time is current.
  return current ?? sorted.last;
}

// DateTime's constructor handles DST gaps by normalising, which is what we want.
DateTime _at(DateTime day, int minutes) =>
    DateTime(day.year, day.month, day.day, minutes ~/ 60, minutes % 60);
