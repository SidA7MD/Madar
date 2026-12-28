import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:madar/app/app.dart';
import 'package:madar/app/router.dart';
import 'package:madar/core/storage.dart';
import 'package:madar/features/adhkar/adhkar_content.dart';
import 'package:madar/features/alarms/alarm_scheduler.dart';
import 'package:madar/features/settings/app_settings.dart';
import 'package:madar/features/today/clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

/// Every screen at 200% system text on a small phone: Flutter fails the test
/// on any overflow, so nothing may clip.
void main() {
  final content = AdhkarContent.fromJson(jsonDecode(File(adhkarAsset).readAsStringSync()) as Map<String, dynamic>);

  Future<void> pump(WidgetTester tester, String location, {bool onboarded = true, double scale = 2.0}) async {
    await initializeDateFormatting('ar');
    SharedPreferences.setMockInitialValues({
      if (onboarded) Storage.kSettings: jsonEncode(const AppSettings(onboardingDone: true).toJson()),
    });
    final prefs = await SharedPreferences.getInstance();
    tester.view.physicalSize = const Size(360 * 3, 740 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(() {
      tester.view.reset();
      tester.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        alarmSchedulerProvider.overrideWithValue(FakeAlarmScheduler()),
        nowFnProvider.overrideWithValue(() => DateTime(2026, 12, 28, 13, 7)),
        adhkarContentProvider.overrideWith((ref) async => content),
      ],
      child: MadarApp(router: buildRouter(initialLocation: location)),
    ));
    await tester.pumpAndSettle();
  }

  for (final scale in [1.0, 2.0]) {
    group('text ${scale}x', () {
      testWidgets('today, before onboarding', (t) => pump(t, '/today', onboarded: false, scale: scale));
      testWidgets('today', (t) => pump(t, '/today', scale: scale));
      testWidgets('times with an open row', (t) async {
        await pump(t, '/times', onboarded: false, scale: scale);
        await t.scrollUntilVisible(find.text('المغرب'), 200, scrollable: find.byType(Scrollable).last);
        await t.tap(find.text('المغرب'));
        await t.pumpAndSettle();
      });
      testWidgets('add time sheet', (t) async {
        await pump(t, '/times', scale: scale);
        await t.tap(find.byTooltip('إضافة وقت'));
        await t.pumpAndSettle();
      });
      testWidgets('adhkar home', (t) => pump(t, '/adhkar', scale: scale));
      testWidgets('adhkar reader, long text', (t) => pump(t, '/adhkar/morning', scale: scale));
      testWidgets('adhkar reader, guidance', (t) async {
        await pump(t, '/adhkar/c15', scale: scale);
        await t.tap(find.byTooltip('الذكر التالي'));
        await t.pumpAndSettle();
        await t.tap(find.byTooltip('الذكر التالي'));
        await t.pumpAndSettle();
      });
      testWidgets('adhkar list', (t) async {
        await pump(t, '/adhkar/morning', scale: scale);
        await t.tap(find.byTooltip('عرض القائمة'));
        await t.pumpAndSettle();
      });
      testWidgets('settings', (t) => pump(t, '/settings', scale: scale));
      testWidgets('alarm screen', (t) => pump(t, '/alarm?p=3&e=0', scale: scale));
    });
  }
}
