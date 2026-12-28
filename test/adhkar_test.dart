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
import 'package:madar/features/adhkar/adhkar_screen.dart';
import 'package:madar/features/adhkar/counters.dart';
import 'package:madar/features/alarms/alarm_scheduler.dart';
import 'package:madar/features/today/clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

AdhkarContent loadContent() =>
    AdhkarContent.fromJson(jsonDecode(File(adhkarAsset).readAsStringSync()) as Map<String, dynamic>);

const tiny = AdhkarContent(
  version: 1,
  source: 'test',
  reviewed: false,
  categories: [
    AdhkarCategory(id: 'a', title: 'فئة أ', items: [
      Dhikr(id: 'a1', label: 'أول', text: 'نص أول', repeat: 3, source: 'مصدر'),
      Dhikr(id: 'a2', label: 'ثان', text: 'نص ثان', repeat: 1, source: 'مصدر'),
    ]),
    AdhkarCategory(id: 'b', title: 'فئة ب', items: [
      Dhikr(id: 'b1', label: 'ب', text: 'نص ب', repeat: 1, source: 'مصدر'),
    ]),
  ],
);

void main() {
  group('adhkar.json (F7)', () {
    final content = loadContent();

    test('is valid: unique ids, text, repeat >= 1, every item has a source', () {
      expect(content.validate(), isEmpty);
    });

    test('has the launch categories', () {
      expect(content.categories.map((c) => c.id), [
        'morning_evening',
        'after_prayer',
        'sleep',
        'waking',
        'mosque',
        'food',
        'travel',
      ]);
    });

    test('is marked unreviewed until a reviewer signs off', () {
      // Flip "reviewed" to true in the JSON only after the sign-off.
      expect(content.reviewed, isFalse);
    });

    test('validate catches bad content', () {
      const bad = AdhkarContent(version: 1, source: '', reviewed: false, categories: [
        AdhkarCategory(id: 'x', title: 'x', items: [
          Dhikr(id: 'd', label: '', text: ' ', repeat: 0, source: ''),
          Dhikr(id: 'd', label: '', text: 'ok', repeat: 1, source: 's'),
        ]),
      ]);
      expect(bad.validate(), containsAll(['d: empty text', 'd: repeat < 1', 'd: no source', 'd: duplicate id']));
    });
  });

  group('counters (F8)', () {
    Future<(ProviderContainer, SharedPreferences)> make(DateTime Function() now, [Map<String, Object> init = const {}]) async {
      SharedPreferences.setMockInitialValues(init);
      final prefs = await SharedPreferences.getInstance();
      final c = ProviderContainer(overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        nowFnProvider.overrideWithValue(now),
      ]);
      addTearDown(c.dispose);
      return (c, prefs);
    }

    test('counts up to the repeat and persists', () async {
      final (c, prefs) = await make(() => DateTime(2026, 12, 28, 9));
      final n = c.read(countersProvider.notifier);
      expect(n.increment('x', 2), 1);
      expect(n.increment('x', 2), 2);
      expect(n.increment('x', 2), 2);
      expect(prefs.getString(Storage.kCounters), contains('"x":2'));
    });

    test('yesterday’s counts are dropped on load', () async {
      final (c, _) = await make(() => DateTime(2026, 12, 29, 6), {
        Storage.kCounters: jsonEncode({'date': '2026-12-28', 'counts': {'x': 5}}),
      });
      expect(c.read(countersProvider).of('x'), 0);
      expect(c.read(countersProvider).date, '2026-12-29');
    });

    test('counts reset when the day changes while the app is open', () async {
      var now = DateTime(2026, 12, 28, 23, 59);
      final (c, _) = await make(() => now);
      final n = c.read(countersProvider.notifier)..increment('x', 10);
      now = DateTime(2026, 12, 29, 0, 1);
      expect(n.increment('x', 10), 1);
    });

    test('reset clears one item, resetAll clears a category', () async {
      final (c, _) = await make(() => DateTime(2026, 12, 28));
      final n = c.read(countersProvider.notifier)
        ..increment('a', 5)
        ..increment('b', 5)
        ..reset('a');
      expect(c.read(countersProvider).of('a'), 0);
      n.resetAll(['b']);
      expect(c.read(countersProvider).of('b'), 0);
    });
  });

  group('adhkar screen', () {
    Future<ProviderContainer> pump(WidgetTester tester) async {
      await initializeDateFormatting('ar');
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(400, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          alarmSchedulerProvider.overrideWithValue(FakeAlarmScheduler()),
          nowFnProvider.overrideWithValue(() => DateTime(2026, 12, 28, 9)),
          adhkarContentProvider.overrideWith((ref) async => tiny),
        ],
        child: MadarApp(router: buildRouter(initialLocation: '/adhkar')),
      ));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(AdhkarScreen)));
    }

    testWidgets('tapping counts, then auto-advances when done', (tester) async {
      final c = await pump(tester);
      expect(find.text('نص أول'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(RingCounter));
        await tester.pump();
      }
      expect(c.read(countersProvider).of('a1'), 3);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();
      expect(find.text('نص ثان'), findsOneWidget);

      // Extra taps on a finished item change nothing.
      await tester.tap(find.byType(RingCounter));
      await tester.pumpAndSettle();
      expect(c.read(countersProvider).of('a2'), 1);
      expect(find.text('أتممت فئة أ'), findsOneWidget);
    });

    testWidgets('category chips switch content and the list opens an item', (tester) async {
      await pump(tester);
      await tester.tap(find.text('فئة ب'));
      await tester.pumpAndSettle();
      expect(find.text('نص ب'), findsOneWidget);

      await tester.tap(find.text('فئة أ'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('عرض القائمة'));
      await tester.pumpAndSettle();
      expect(find.text('نص ثان'), findsOneWidget);
      await tester.tap(find.text('نص ثان'));
      await tester.pumpAndSettle();
      expect(find.byType(RingCounter), findsOneWidget);
      expect(find.text('٢ / ٢'), findsOneWidget);
    });

    testWidgets('the counter is labelled for screen readers', (tester) async {
      await pump(tester);
      expect(find.bySemanticsLabel('عدّاد، ٠ من ٣، انقر للعدّ'), findsOneWidget);
    });
  });
}
