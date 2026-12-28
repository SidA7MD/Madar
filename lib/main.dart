import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'app/router.dart';
import 'core/storage.dart';
import 'features/alarms/alarm_scheduler.dart';
import 'features/alarms/alarm_screen.dart';
import 'features/alarms/local_alarm_scheduler.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Settings and prayers are needed for the first frame; both are tiny.
  final results = await Future.wait([
    SharedPreferences.getInstance(),
    initializeDateFormatting('ar'),
  ]);

  // The router must exist before a notification tap can navigate.
  GoRouter? router;
  AlarmScheduler scheduler = const NoopAlarmScheduler();
  String? launchPayload;
  try {
    final local = await LocalAlarmScheduler.init(
      onOpen: (payload) => router?.go(alarmLocation(payload)),
    );
    scheduler = local;
    launchPayload = local.launchPayload;
  } catch (e, st) {
    // The app must still open; the warning banner shows alarms are off.
    debugPrint('Alarm scheduler failed to start: $e\n$st');
  }
  router = buildRouter(
    initialLocation: launchPayload != null ? alarmLocation(launchPayload) : '/today',
  );

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(results[0] as SharedPreferences),
        alarmSchedulerProvider.overrideWithValue(scheduler),
      ],
      child: MadarApp(router: router),
    ),
  );
}
