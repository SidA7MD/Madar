import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../times/prayer_time.dart';

/// Owns every scheduled OS notification. [sync] rebuilds them all from the
/// saved prayers: cancel everything, then schedule daily repeats.
abstract interface class AlarmScheduler {
  Future<void> sync(List<PrayerTime> prayers);
  Future<void> cancelAll();
}

/// Placeholder until Phase 4 adds the flutter_local_notifications scheduler.
class NoopAlarmScheduler implements AlarmScheduler {
  const NoopAlarmScheduler();

  @override
  Future<void> sync(List<PrayerTime> prayers) async {}

  @override
  Future<void> cancelAll() async {}
}

final alarmSchedulerProvider =
    Provider<AlarmScheduler>((ref) => const NoopAlarmScheduler());
