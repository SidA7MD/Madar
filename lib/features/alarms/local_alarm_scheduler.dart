import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../times/prayer_time.dart';
import 'alarm_plan.dart';
import 'alarm_scheduler.dart';

/// Called when an alarm opens the app, with its payload.
typedef OpenAlarm = void Function(String? payload);

/// Runs on a background isolate when an iOS notification action is pressed.
@pragma('vm:entry-point')
void onBackgroundAction(NotificationResponse response) {}

/// Alarms that ring with the app closed and survive a reboot.
///
/// Android: Madar's native alarm engine (`android/.../alarm`). It wakes with
/// `setAlarmClock` (not delayed by Doze or battery saver) and plays the sound
/// itself on the alarm stream, so silent mode and the lock screen don't mute it.
/// Notification sounds were muted by Samsung's silent mode and lock screen.
///
/// iOS: daily repeating time-sensitive notifications. iOS cannot ring like a
/// clock app; silent mode and Focus may mute them (see the build doc).
class LocalAlarmScheduler implements AlarmScheduler {
  LocalAlarmScheduler._(this._plugin);

  final FlutterLocalNotificationsPlugin _plugin;
  static const _native = MethodChannel('madar/alarms');

  /// Payload of the alarm that launched the app, if any.
  String? launchPayload;

  static Future<LocalAlarmScheduler> init({required OpenAlarm onOpen}) async {
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        // Ask later, after explaining why (onboarding).
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) => onOpen(r.payload),
      onDidReceiveBackgroundNotificationResponse: onBackgroundAction,
    );
    final scheduler = LocalAlarmScheduler._(plugin);

    if (Platform.isAndroid) {
      _native.setMethodCallHandler((call) async {
        if (call.method == 'open') onOpen(call.arguments as String?);
      });
      scheduler.launchPayload = await _native.invokeMethod<String>('launchPayload');
      // Alarms scheduled by the earlier notification-based version.
      await plugin.cancelAll();
    } else {
      tzdata.initializeTimeZones();
      await _setLocalZone();
      final launch = await plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp ?? false) {
        scheduler.launchPayload = launch!.notificationResponse?.payload;
      }
    }
    return scheduler;
  }

  static Future<void> _setLocalZone() async {
    try {
      final info = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(info.identifier));
    } catch (e) {
      // Unknown zone name: keep the previous one rather than fail scheduling.
      debugPrint('Time zone lookup failed: $e');
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  IOSFlutterLocalNotificationsPlugin? get _ios =>
      _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();

  static String _body(PlannedAlarm a) =>
      a.early ? 'بعد ${a.prayer.earlyMin} دقائق' : 'حان الآن وقت ${a.prayer.name}';

  @override
  Future<void> sync(List<PrayerTime> prayers, {String sound = ''}) async {
    final plan = planAlarms(prayers);
    if (Platform.isAndroid) {
      await _native.invokeMethod<void>('sync', [
        for (final a in plan)
          {
            'id': a.id,
            'title': a.prayer.name,
            'body': _body(a),
            'minutes': a.minutes,
            'early': a.early,
            'payload': a.payload,
            // Early alerts are short reminders and use the phone's alarm tone.
            'sound': a.early ? '' : sound,
          },
      ]);
      return;
    }
    // The zone may have changed since the last sync (travel, settings).
    await _setLocalZone();
    await _plugin.cancelAll();
    for (final a in plan) {
      final next = nextOccurrence(a.minutes, tz.TZDateTime.now(tz.local));
      await _plugin.zonedSchedule(
        id: a.id,
        title: a.prayer.name,
        body: _body(a),
        scheduledDate: tz.TZDateTime(tz.local, next.year, next.month, next.day, next.hour, next.minute),
        notificationDetails: _iosDetails(early: a.early),
        androidScheduleMode: AndroidScheduleMode.alarmClock,
        matchDateTimeComponents: DateTimeComponents.time,
        payload: a.payload,
      );
    }
  }

  @override
  Future<void> cancelAll() async {
    if (Platform.isAndroid) {
      await _native.invokeMethod<void>('cancelAll');
    } else {
      await _plugin.cancelAll();
    }
  }

  @override
  Future<DateTime> scheduleTest({String sound = ''}) async {
    const title = 'تنبيه تجريبي';
    const body = 'إن سمعت هذا فالتنبيهات تعمل';
    if (Platform.isAndroid) {
      final ms = await _native.invokeMethod<int>('scheduleTest', {'title': title, 'body': body, 'sound': sound});
      return DateTime.fromMillisecondsSinceEpoch(ms ?? 0);
    }
    final at = tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1));
    await _plugin.zonedSchedule(
      id: testAlarmId,
      title: title,
      body: body,
      scheduledDate: at,
      notificationDetails: _iosDetails(early: false),
      androidScheduleMode: AndroidScheduleMode.alarmClock,
      payload: '0|0',
    );
    return at;
  }

  /// Stops the sound. On Android the daily repeat is untouched; on iOS
  /// cancelling removes it, so the caller syncs again either way.
  @override
  Future<void> stop(int notificationId) async {
    if (Platform.isAndroid) {
      await _native.invokeMethod<void>('stopRinging');
    } else {
      await _plugin.cancel(id: notificationId);
    }
  }

  @override
  Future<PickedSound?> pickSound(String current) async {
    if (!Platform.isAndroid) return null;
    final r = await _native.invokeMapMethod<String, String>('pickSound', {'current': current});
    if (r == null) return null;
    return PickedSound(uri: r['uri'] ?? '', title: r['title'] ?? '');
  }

  @override
  Future<AlarmPermissions> checkPermissions() async {
    if (Platform.isAndroid) {
      final status = await _native.invokeMapMethod<String, bool>('status') ?? const {};
      return AlarmPermissions(
        notifications: await _android?.areNotificationsEnabled() ?? false,
        exactAlarms: status['exactAlarms'] ?? true,
        fullScreen: status['fullScreen'] ?? true,
        batteryUnrestricted: status['batteryUnrestricted'] ?? true,
      );
    }
    if (Platform.isIOS) {
      final options = await _ios?.checkPermissions();
      return AlarmPermissions(notifications: options?.isEnabled ?? false, exactAlarms: true);
    }
    return AlarmPermissions.granted;
  }

  /// Asks for notifications (and exact alarms on Android 12), then for the
  /// battery exemption. The full-screen setting is a separate settings page,
  /// offered by the banner, so two system screens never stack.
  @override
  Future<AlarmPermissions> requestPermissions() async {
    if (Platform.isAndroid) {
      await _android?.requestNotificationsPermission();
      var p = await checkPermissions();
      if (!p.exactAlarms) await _android?.requestExactAlarmsPermission();
      p = await checkPermissions();
      if (p.notifications && !p.batteryUnrestricted) {
        await _native.invokeMethod<void>('requestBatteryExemption');
      }
      return checkPermissions();
    }
    if (Platform.isIOS) {
      await _ios?.requestPermissions(alert: true, sound: true, badge: false);
    }
    return checkPermissions();
  }

  @override
  Future<void> fix(AlarmIssue issue) async {
    switch (issue) {
      case AlarmIssue.notifications:
        await _android?.requestNotificationsPermission();
        await _ios?.requestPermissions(alert: true, sound: true);
      case AlarmIssue.exactAlarms:
        await _android?.requestExactAlarmsPermission();
      case AlarmIssue.battery:
        await _native.invokeMethod<void>('requestBatteryExemption');
      case AlarmIssue.fullScreen:
        await _native.invokeMethod<void>('openFullScreenSettings');
    }
  }

  static NotificationDetails _iosDetails({required bool early}) => NotificationDetails(
        iOS: DarwinNotificationDetails(
          presentAlert: true,
          presentSound: true,
          interruptionLevel: early ? InterruptionLevel.active : InterruptionLevel.timeSensitive,
        ),
      );
}
