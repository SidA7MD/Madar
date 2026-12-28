import 'package:madar/features/alarms/alarm_scheduler.dart';
import 'package:madar/features/times/prayer_time.dart';

/// Records every call so tests can check alarms follow saved data.
class FakeAlarmScheduler implements AlarmScheduler {
  final syncs = <List<PrayerTime>>[];
  final stopped = <int>[];
  int cancels = 0;
  int tests = 0;
  AlarmPermissions permissions = AlarmPermissions.granted;
  AlarmPermissions afterRequest = AlarmPermissions.granted;
  int requests = 0;

  final sounds = <String>[];
  PickedSound? nextPick;

  @override
  Future<void> sync(List<PrayerTime> prayers, {String sound = ''}) async {
    syncs.add(List.of(prayers));
    sounds.add(sound);
  }

  @override
  Future<PickedSound?> pickSound(String current) async => nextPick;

  @override
  Future<void> cancelAll() async => cancels++;

  @override
  Future<DateTime> scheduleTest({String sound = ''}) async {
    tests++;
    return DateTime(2026);
  }

  @override
  Future<void> stop(int notificationId) async => stopped.add(notificationId);

  @override
  Future<AlarmPermissions> checkPermissions() async => permissions;

  final fixed = <AlarmIssue>[];

  @override
  Future<void> fix(AlarmIssue issue) async => fixed.add(issue);

  @override
  Future<AlarmPermissions> requestPermissions() async {
    requests++;
    return permissions = afterRequest;
  }
}
