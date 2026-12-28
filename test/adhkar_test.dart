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
import 'package:madar/features/adhkar/adhkar_reader_screen.dart';
import 'package:madar/features/adhkar/adhkar_widgets.dart';
import 'package:madar/features/adhkar/counters.dart';
import 'package:madar/features/alarms/alarm_scheduler.dart';
import 'package:madar/features/times/prayer_time.dart';
import 'package:madar/features/today/clock.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

AdhkarContent loadContent() =>
    AdhkarContent.fromJson(jsonDecode(File(adhkarAsset).readAsStringSync()) as Map<String, dynamic>);

AdhkarContent tiny() => AdhkarContent(version: 2, source: 'test', reviewed: false, sections: const [
      AdhkarSection(title: 'أذكار اليوم', categories: [
        AdhkarCategory(id: 'morning', title: 'أذكار الصباح', items: [
          Dhikr(id: 'm1', title: 'أول', text: 'نص أول', repeat: 3, source: 'مصدر', note: 'تنبيه تجريبي'),
          Dhikr(id: 'm2', kind: DhikrKind.guidance, text: 'إرشاد تجريبي', repeat: 1, source: 'مصدر'),
          Dhikr(id: 'm3', text: 'نص ثالث', repeat: 1, source: 'مصدر', virtue: 'فضل تجريبي'),
        ]),
        AdhkarCategory(id: 'evening', title: 'أذكار المساء', items: [
          Dhikr(id: 'e1', text: 'نص المساء', repeat: 1, source: 'مصدر'),
        ]),
      ]),
      AdhkarSection(title: 'السفر', categories: [
        AdhkarCategory(id: 'c96', title: 'دعاء السفر', items: [
          Dhikr(id: 't1', text: 'اللهم إنا نسألك في سفرنا هذا', repeat: 1, source: 'مصدر'),
        ]),
      ]),
    ]);

void main() {
  group('adhkar.json (F7)', () {
    final content = loadContent();
    final morning = content.category(morningId)!;
    final evening = content.category(eveningId)!;

    test('passes validation: ids, text, counts, sources, no leftover brackets', () {
      expect(content.validate(), isEmpty);
    });

    test('morning and evening are separate categories', () {
      expect(morning.title, 'أذكار الصباح');
      expect(evening.title, 'أذكار المساء');
      expect(morning.items.length, greaterThan(20));
      expect(evening.items.length, greaterThan(20));
    });

    test('evening uses the evening wording', () {
      final texts = evening.items.map((d) => d.text).join(' ');
      expect(texts, contains('أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ'));
      expect(texts, contains('أَمْسَيْتُ أُشْهِدُكَ'));
      expect(texts, isNot(contains('أَصْبَحْنَا وَأَصْبَحَ')));
      final mtexts = morning.items.map((d) => d.text).join(' ');
      expect(mtexts, contains('أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ'));
      expect(mtexts, isNot(contains('أَمْسَيْتُ')));
    });

    test('morning-only and evening-only adhkar are in the right place', () {
      bool has(AdhkarCategory c, String s) => c.items.any((d) => d.text.contains(s));
      expect(has(morning, 'عِلْماً نَافِعاً'), isTrue);
      expect(has(evening, 'عِلْماً نَافِعاً'), isFalse);
      expect(has(evening, 'بِكَلِمَاتِ اللَّهِ التَّامَّاتِ'), isTrue);
      expect(has(morning, 'بِكَلِمَاتِ اللَّهِ التَّامَّاتِ'), isFalse);
    });

    test('counts come from the book, not the API field', () {
      final hasbi = morning.items.firstWhere((d) => d.text.startsWith('حَسْبِيَ اللَّهُ'));
      expect(hasbi.repeat, 7);
      expect(morning.items.firstWhere((d) => d.title == 'سورة الإخلاص').repeat, 3);
    });

    test('instructions are not mixed into the words', () {
      for (final c in content.categories) {
        for (final d in c.items.where((d) => !d.isGuidance)) {
          expect(d.text, isNot(contains('ثلاث مرات')), reason: d.id);
          expect(d.text, isNot(contains('وإذا أمسى')), reason: d.id);
          expect(d.text, isNot(contains('يَبْدَأُ بِرِجْلِهِ')), reason: d.id);
        }
      }
    });

    test('Quran passages carry verse numbers', () {
      final kursi = morning.items.firstWhere((d) => d.title == 'آية الكرسي');
      expect(kursi.text, contains('٢٥٥'));
      final ikhlas = morning.items.firstWhere((d) => d.title == 'سورة الإخلاص');
      expect(ikhlas.text, contains('١'));
      expect(ikhlas.text, contains('٤'));
    });

    test('covers every section of the book', () {
      expect(content.sections.length, greaterThanOrEqualTo(12));
      expect(content.categories.length, greaterThan(100));
    });

    test('stays unreviewed until a reviewer signs off', () {
      expect(content.reviewed, isFalse);
    });
  });

  group('timelyCategory', () {
    final prayers = PrayerTime.samples(); // الفجر 5:00, العصر 15:45
    test('morning from الفجر until العصر', () {
      expect(timelyCategory(prayers, DateTime(2026, 1, 1, 5, 0)), morningId);
      expect(timelyCategory(prayers, DateTime(2026, 1, 1, 15, 44)), morningId);
    });
    test('evening from العصر until الفجر', () {
      expect(timelyCategory(prayers, DateTime(2026, 1, 1, 15, 45)), eveningId);
      expect(timelyCategory(prayers, DateTime(2026, 1, 1, 2, 0)), eveningId);
    });
  });

  group('helpers', () {
    test('Arabic counts read naturally', () {
      expect(timesLabel(1), 'مرة');
      expect(timesLabel(2), 'مرتان');
      expect(timesLabel(3), '٣ مرات');
      expect(timesLabel(33), '٣٣ مرة');
      expect(adhkarCount(11), '١١ ذكرًا');
    });

    test('search ignores diacritics and letter forms', () {
      expect(normalizeArabic('أَذْكَارُ الصَّبَاحِ'), contains(normalizeArabic('اذكار الصباح')));
      expect(normalizeArabic('دعاء السفر'), normalizeArabic('دعاء السفر'));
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
    });

    test('counts reset when the day changes while the app is open', () async {
      var now = DateTime(2026, 12, 28, 23, 59);
      final (c, _) = await make(() => now);
      final n = c.read(countersProvider.notifier)..increment('x', 10);
      now = DateTime(2026, 12, 29, 0, 1);
      expect(n.increment('x', 10), 1);
    });
  });

  group('screens', () {
    Future<ProviderContainer> pump(WidgetTester tester, String location, {DateTime? now}) async {
      await initializeDateFormatting('ar');
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.binding.setSurfaceSize(const Size(400, 860));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final content = tiny();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          alarmSchedulerProvider.overrideWithValue(FakeAlarmScheduler()),
          nowFnProvider.overrideWithValue(() => now ?? DateTime(2026, 12, 28, 9)),
          adhkarContentProvider.overrideWith((ref) async => content),
        ],
        child: MadarApp(router: buildRouter(initialLocation: location)),
      ));
      await tester.pumpAndSettle();
      return ProviderScope.containerOf(tester.element(find.byType(MadarApp)));
    }

    testWidgets('home highlights the adhkar for the current time', (tester) async {
      await pump(tester, '/adhkar', now: DateTime(2026, 12, 28, 9));
      expect(find.text('أذكار الصباح'), findsOneWidget);
      expect(find.text('أذكار المساء'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('أذكار الصباح.*وقتها الآن')), findsOneWidget);
      expect(find.text('دعاء السفر'), findsOneWidget);
    });

    testWidgets('search finds categories by title and by text', (tester) async {
      await pump(tester, '/adhkar');
      await tester.enterText(find.byType(TextField), 'سفرنا');
      await tester.pumpAndSettle();
      expect(find.text('دعاء السفر'), findsOneWidget);
      expect(find.text('أذكار الصباح'), findsNothing);

      await tester.enterText(find.byType(TextField), 'لا شيء هنا');
      await tester.pumpAndSettle();
      expect(find.textContaining('لا نتائج'), findsOneWidget);
    });

    testWidgets('opening a category shows the reader', (tester) async {
      await pump(tester, '/adhkar');
      await tester.tap(find.text('أذكار الصباح'));
      await tester.pumpAndSettle();
      expect(find.byType(AdhkarReaderScreen), findsOneWidget);
      expect(find.text('نص أول'), findsOneWidget);
    });

    testWidgets('reader keeps the note apart, counts, skips guidance, then completes', (tester) async {
      final c = await pump(tester, '/adhkar/morning');
      expect(find.text('نص أول'), findsOneWidget);
      expect(find.textContaining('تنبيه تجريبي'), findsOneWidget);
      expect(find.text('٣ مرات'), findsOneWidget);

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byType(RingCounter));
        await tester.pump();
      }
      expect(c.read(countersProvider).of('m1'), 3);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      // Guidance: no counter, a "next" button instead.
      expect(find.text('إرشاد تجريبي'), findsOneWidget);
      expect(find.byType(RingCounter), findsNothing);
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.textContaining('فضل تجريبي'), findsOneWidget);
      await tester.tap(find.byType(RingCounter));
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();
      expect(find.text('تقبّل الله منك'), findsOneWidget);

      await tester.tap(find.text('البدء من جديد'));
      await tester.pumpAndSettle();
      expect(c.read(countersProvider).of('m1'), 0);
      expect(find.text('نص أول'), findsOneWidget);
    });

    testWidgets('the counter is labelled for screen readers', (tester) async {
      await pump(tester, '/adhkar/morning');
      expect(find.bySemanticsLabel('عدّاد، ٠ من ٣، انقر للعدّ'), findsOneWidget);
    });
  });
}
