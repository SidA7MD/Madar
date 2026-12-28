import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../times/prayer_time.dart';

/// What the OS currently allows. Drives the warning banner.
@immutable
class AlarmPermissions {
  const AlarmPermissions({
    required this.notifications,
    required this.exactAlarms,
    this.fullScreen = true,
    this.batteryUnrestricted = true,
  });

  final bool notifications;
  final bool exactAlarms;

  /// Android 14+: the alarm screen may show over the lock screen.
  final bool fullScreen;

  /// Android: battery optimisation will not delay or kill the alarm.
  final bool batteryUnrestricted;

  bool get allGranted => notifications && exactAlarms && fullScreen && batteryUnrestricted;

  /// The most important missing permission, or null when all are granted.
  AlarmIssue? get firstIssue {
    if (!notifications) return AlarmIssue.notifications;
    if (!exactAlarms) return AlarmIssue.exactAlarms;
    if (!batteryUnrestricted) return AlarmIssue.battery;
    if (!fullScreen) return AlarmIssue.fullScreen;
    return null;
  }

  static const granted = AlarmPermissions(notifications: true, exactAlarms: true);

  @override
  bool operator ==(Object other) =>
      other is AlarmPermissions &&
      other.notifications == notifications &&
      other.exactAlarms == exactAlarms &&
      other.fullScreen == fullScreen &&
      other.batteryUnrestricted == batteryUnrestricted;

  @override
  int get hashCode => Object.hash(notifications, exactAlarms, fullScreen, batteryUnrestricted);
}

enum AlarmIssue { notifications, exactAlarms, battery, fullScreen }

/// A tone picked in the system picker. An empty [uri] means the phone's alarm tone.
@immutable
class PickedSound {
  const PickedSound({required this.uri, required this.title});

  final String uri;
  final String title;
}

/// Owns every scheduled OS notification. [sync] rebuilds them all from the
/// saved prayers: cancel everything, then schedule daily repeats.
abstract interface class AlarmScheduler {
  /// [sound] is a content URI; empty means the phone's alarm tone.
  Future<void> sync(List<PrayerTime> prayers, {String sound = ''});
  Future<void> cancelAll();

  /// One-off alarm a minute from now. Returns when it will ring.
  Future<DateTime> scheduleTest({String sound = ''});

  /// Opens the system tone picker, which previews tones before saving.
  /// Null when cancelled or not available on this platform.
  Future<PickedSound?> pickSound(String current);

  /// Stops a ringing alarm. Also removes its daily repeat: sync afterwards.
  Future<void> stop(int notificationId);

  Future<AlarmPermissions> checkPermissions();
  Future<AlarmPermissions> requestPermissions();

  /// Opens the system screen that fixes [issue].
  Future<void> fix(AlarmIssue issue);
}

/// Used in tests and on platforms without notifications.
class NoopAlarmScheduler implements AlarmScheduler {
  const NoopAlarmScheduler();

  @override
  Future<void> sync(List<PrayerTime> prayers, {String sound = ''}) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<DateTime> scheduleTest({String sound = ''}) async => DateTime.now().add(const Duration(minutes: 1));

  @override
  Future<PickedSound?> pickSound(String current) async => null;

  @override
  Future<void> stop(int notificationId) async {}

  @override
  Future<AlarmPermissions> checkPermissions() async => AlarmPermissions.granted;

  @override
  Future<AlarmPermissions> requestPermissions() async => AlarmPermissions.granted;

  @override
  Future<void> fix(AlarmIssue issue) async {}
}

/// Overridden in `main()` with the real scheduler.
final alarmSchedulerProvider = Provider<AlarmScheduler>((ref) => const NoopAlarmScheduler());

/// Current permission state; refreshed on resume and after asking.
final alarmPermissionsProvider =
    NotifierProvider<AlarmPermissionsController, AlarmPermissions>(AlarmPermissionsController.new);

class AlarmPermissionsController extends Notifier<AlarmPermissions> {
  @override
  AlarmPermissions build() {
    // Optimistic until the first check finishes, so no banner flashes.
    Future.microtask(refresh);
    return AlarmPermissions.granted;
  }

  Future<void> refresh() async {
    final p = await ref.read(alarmSchedulerProvider).checkPermissions();
    if (ref.mounted) state = p;
  }

  Future<AlarmPermissions> request() async {
    final p = await ref.read(alarmSchedulerProvider).requestPermissions();
    if (ref.mounted) state = p;
    return p;
  }
}
