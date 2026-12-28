import 'package:flutter/foundation.dart';

import '../../core/time_utils.dart';
import '../times/prayer_time.dart';

/// One daily repeating notification to schedule.
@immutable
class PlannedAlarm {
  const PlannedAlarm({required this.id, required this.prayer, required this.minutes, required this.early});

  /// `prayer.id * 10` at prayer time, `+ 1` for the early alert.
  final int id;
  final PrayerTime prayer;

  /// Minutes after midnight the notification fires.
  final int minutes;
  final bool early;

  /// Notification payload: `prayerId|early`, read back when the user taps it.
  String get payload => '${prayer.id}|${early ? 1 : 0}';

  @override
  String toString() => 'PlannedAlarm($id, ${prayer.name}, ${TimeUtils.format12(minutes)}, early: $early)';
}

/// Reserved id for the "test alarm in 1 minute" notification.
const testAlarmId = 9999;

/// Every notification the enabled prayers need: one at the time, plus one for
/// the early alert. At most (6 + 20) * 2 = 52, under the iOS limit of 64.
List<PlannedAlarm> planAlarms(List<PrayerTime> prayers) => [
      for (final p in prayers.where((p) => p.enabled)) ...[
        PlannedAlarm(id: p.id * 10, prayer: p, minutes: p.minutes, early: false),
        if (p.earlyMin > 0)
          PlannedAlarm(
            id: p.id * 10 + 1,
            prayer: p,
            // 0:05 with a 10 minute early alert fires at 23:55 the day before.
            minutes: TimeUtils.normalize(p.minutes - p.earlyMin),
            early: true,
          ),
      ],
    ];

/// Next local time at [minutes] after [now]; tomorrow if it has passed.
DateTime nextOccurrence(int minutes, DateTime now) {
  var t = DateTime(now.year, now.month, now.day, minutes ~/ 60, minutes % 60);
  if (!t.isAfter(now)) t = DateTime(now.year, now.month, now.day + 1, minutes ~/ 60, minutes % 60);
  return t;
}

/// Parses a payload written by [PlannedAlarm.payload].
({int prayerId, bool early})? parsePayload(String? payload) {
  final parts = payload?.split('|');
  if (parts == null || parts.length != 2) return null;
  final id = int.tryParse(parts[0]);
  if (id == null) return null;
  return (prayerId: id, early: parts[1] == '1');
}
