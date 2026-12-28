import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:madar/app/app.dart';
import 'package:madar/core/storage.dart';
import 'package:madar/features/alarms/alarm_scheduler.dart';
import 'package:madar/features/times/prayers_controller.dart';
import 'package:madar/features/today/clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

Future<ProviderContainer> pumpApp(WidgetTester tester, {required DateTime now}) async {
  await initializeDateFormatting('ar');
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.binding.setSurfaceSize(const Size(400, 860));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        alarmSchedulerProvider.overrideWithValue(FakeAlarmScheduler()),
        nowFnProvider.overrideWithValue(() => now),
      ],
      child: const MadarApp(),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(MadarApp)));
}

void main() {
  testWidgets('starts right-to-left on Today with three tabs', (tester) async {
    await pumpApp(tester, now: DateTime(2026, 12, 28, 13, 0));

    expect(Directionality.of(tester.element(find.byType(NavigationBar))), TextDirection.rtl);
    expect(find.text('اليوم'), findsWidgets);
    expect(find.text('الأذكار'), findsOneWidget);
    expect(find.text('الأوقات'), findsOneWidget);

    // 13:00 → next is العصر at 15:45, 2:45:00 away.
    expect(find.text('الصلاة القادمة'), findsOneWidget);
    expect(find.textContaining('02:45:00'), findsOneWidget);
    expect(find.text('القادمة'), findsOneWidget);
  });

  testWidgets('after العشاء the countdown targets tomorrow’s الفجر', (tester) async {
    await pumpApp(tester, now: DateTime(2026, 12, 28, 22, 0));
    expect(find.text('الصلاة القادمة · غدًا'), findsOneWidget);
    expect(find.textContaining('07:00:00'), findsOneWidget);
  });

  testWidgets('bell on Today toggles the alarm', (tester) async {
    final c = await pumpApp(tester, now: DateTime(2026, 12, 28, 13, 0));
    await tester.ensureVisible(find.byTooltip('إيقاف تنبيه العصر'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('إيقاف تنبيه العصر'));
    await tester.pumpAndSettle();
    expect(c.read(prayersProvider).firstWhere((p) => p.name == 'العصر').enabled, isFalse);
    expect(find.byTooltip('تشغيل تنبيه العصر'), findsOneWidget);
  });

  testWidgets('add sheet validates empty name and duplicate time', (tester) async {
    final c = await pumpApp(tester, now: DateTime(2026, 12, 28, 13, 0));
    await tester.tap(find.text('الأوقات'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('إضافة وقت'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await tester.pumpAndSettle();
    expect(find.text('اكتب اسمًا للوقت'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'الوتر');
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await tester.pumpAndSettle();

    expect(c.read(prayersProvider).where((p) => p.custom).single.name, 'الوتر');
    expect(find.text('الوتر'), findsOneWidget);

    // Same default minute again → duplicate.
    await tester.tap(find.byTooltip('إضافة وقت'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'آخر');
    await tester.tap(find.widgetWithText(FilledButton, 'إضافة'));
    await tester.pumpAndSettle();
    expect(find.text('يوجد وقت آخر في هذه الدقيقة'), findsOneWidget);
  });

  testWidgets('rows expand to show early alert chips and change them', (tester) async {
    final c = await pumpApp(tester, now: DateTime(2026, 12, 28, 13, 0));
    await tester.tap(find.text('الأوقات'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('المغرب'));
    await tester.pumpAndSettle();
    expect(find.text('التنبيه المبكر'), findsOneWidget);

    await tester.ensureVisible(find.text('10 د'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10 د'));
    await tester.pumpAndSettle();
    expect(c.read(prayersProvider).firstWhere((p) => p.name == 'المغرب').earlyMin, 10);
    expect(find.text('تنبيه قبل 10 دقائق وعند الوقت'), findsOneWidget);
  });

  testWidgets('fixed times have no delete button', (tester) async {
    await pumpApp(tester, now: DateTime(2026, 12, 28, 13, 0));
    await tester.tap(find.text('الأوقات'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('الفجر'));
    await tester.pumpAndSettle();
    expect(find.text('حذف هذا الوقت'), findsNothing);
  });
}
