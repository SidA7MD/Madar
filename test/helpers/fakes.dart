import 'package:madar/features/alarms/alarm_scheduler.dart';
import 'package:madar/features/times/prayer_time.dart';

/// Records every sync so tests can check alarms follow saved data.
class FakeAlarmScheduler implements AlarmScheduler {
  final syncs = <List<PrayerTime>>[];
  int cancels = 0;

  @override
  Future<void> sync(List<PrayerTime> prayers) async => syncs.add(List.of(prayers));

  @override
  Future<void> cancelAll() async => cancels++;
}
