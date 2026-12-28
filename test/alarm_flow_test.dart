import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:madar/app/app.dart';
import 'package:madar/app/router.dart';
import 'package:madar/core/storage.dart';
import 'package:madar/features/alarms/alarm_scheduler.dart';
import 'package:madar/features/alarms/alarm_screen.dart';
import 'package:madar/features/settings/app_settings.dart';
import 'package:madar/features/today/clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

Future<FakeAlarmScheduler> pump(
  WidgetTester tester, {
  bool onboarded = false,
  String initial = '/today',
  FakeAlarmScheduler? scheduler,
  List<String>? openedSettings,
}) async {
  await initializeDateFormatting('ar');
  SharedPreferences.setMockInitialValues({
    if (onboarded) Storage.kSettings: jsonEncode(const AppSettings(onboardingDone: true).toJson()),
  });
  final prefs = await SharedPreferences.getInstance();
  final fake = scheduler ?? FakeAlarmScheduler();
  await tester.binding.setSurfaceSize(const Size(400, 860));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        alarmSchedulerProvider.overrideWithValue(fake),
        nowFnProvider.overrideWithValue(() => DateTime(2026, 12, 28, 13)),
        openSettingsProvider.overrideWithValue(() async => openedSettings?.add('open')),
      ],
      child: MadarApp(router: buildRouter(initialLocation: initial)),
    ),
  );
  await tester.pumpAndSettle();
  return fake;
}

void main() {
  testWidgets('no alarms are scheduled before the times are confirmed', (tester) async {
    final fake = await pump(tester);
    expect(fake.syncs, isEmpty);
  });

  testWidgets('alarms sync after the first frame once onboarded', (tester) async {
    final fake = await pump(tester, onboarded: true);
    expect(fake.syncs, hasLength(1));
    expect(fake.syncs.single, hasLength(6));
  });

  testWidgets('confirming times explains, asks for permission, then syncs', (tester) async {
    final fake = await pump(tester);
    await tester.tap(find.text('الأوقات'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('راجعت الأوقات وهي صحيحة'));
    await tester.pumpAndSettle();
    expect(find.text('السماح بالتنبيهات'), findsOneWidget);

    await tester.tap(find.text('متابعة'));
    await tester.pumpAndSettle();
    expect(fake.requests, 1);
    expect(fake.syncs, hasLength(1));
    expect(find.text('أوقات تجريبية'), findsNothing);
  });

  testWidgets('refused permission shows a warning that reopens settings', (tester) async {
    final opened = <String>[];
    final fake = FakeAlarmScheduler()
      ..permissions = const AlarmPermissions(notifications: false, exactAlarms: true);
    await pump(tester, onboarded: true, scheduler: fake, openedSettings: opened);

    expect(find.text('الإشعارات مغلقة، فلن يرنّ أي تنبيه.'), findsOneWidget);
    await tester.tap(find.text('إصلاح'));
    await tester.pumpAndSettle();
    expect(fake.fixed, [AlarmIssue.notifications]);
    expect(opened, ['open']);
  });

  testWidgets('battery and lock-screen issues are offered one at a time', (tester) async {
    final fake = FakeAlarmScheduler()
      ..permissions = const AlarmPermissions(
        notifications: true,
        exactAlarms: true,
        batteryUnrestricted: false,
        fullScreen: false,
      );
    await pump(tester, onboarded: true, scheduler: fake);
    expect(find.textContaining('توفير البطارية'), findsOneWidget);
    expect(find.textContaining('بملء الشاشة'), findsNothing);

    fake.permissions = const AlarmPermissions(notifications: true, exactAlarms: true, fullScreen: false);
    await tester.tap(find.text('إصلاح'));
    await tester.pumpAndSettle();
    expect(fake.fixed, [AlarmIssue.battery]);
    expect(find.textContaining('بملء الشاشة'), findsOneWidget);
  });

  testWidgets('alarm screen stops the alarm and restores the daily repeat', (tester) async {
    final fake = await pump(tester, onboarded: true, initial: '/alarm?p=3&e=0');
    expect(find.text('الظهر'), findsOneWidget);
    expect(find.text('حان الآن وقت الصلاة'), findsOneWidget);
    final syncsBefore = fake.syncs.length;

    await tester.tap(find.text('إيقاف'));
    await tester.pumpAndSettle();
    expect(fake.stopped, [30]);
    expect(fake.syncs.length, syncsBefore + 1);
    expect(find.text('الصلاة القادمة'), findsOneWidget);
  });

  testWidgets('settings schedules a test alarm', (tester) async {
    final fake = await pump(tester, onboarded: true, initial: '/settings');
    await tester.tap(find.text('تجربة التنبيه'));
    await tester.pumpAndSettle();
    expect(fake.tests, 1);
    expect(find.textContaining('سيرنّ التنبيه بعد دقيقة'), findsOneWidget);
  });

  testWidgets('choosing an alarm sound saves it and resyncs every alarm (F10)', (tester) async {
    final fake = FakeAlarmScheduler()..nextPick = const PickedSound(uri: 'content://media/internal/audio/7', title: 'Morning');
    await pump(tester, onboarded: true, initial: '/settings', scheduler: fake);
    expect(find.text('نغمة المنبّه في الهاتف'), findsOneWidget);
    final before = fake.syncs.length;

    await tester.tap(find.text('صوت المنبّه'));
    await tester.pumpAndSettle();
    expect(find.text('Morning'), findsOneWidget);
    expect(fake.syncs.length, before + 1);
    expect(fake.sounds.last, 'content://media/internal/audio/7');

    // Cancelling the picker changes nothing.
    fake.nextPick = null;
    await tester.tap(find.text('صوت المنبّه'));
    await tester.pumpAndSettle();
    expect(find.text('Morning'), findsOneWidget);
  });

  test('router knows the alarm route', () {
    final r = buildRouter(initialLocation: '/alarm?p=0&e=0');
    expect(r, isA<GoRouter>());
  });
}
