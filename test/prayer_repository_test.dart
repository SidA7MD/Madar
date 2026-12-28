import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:madar/core/storage.dart';
import 'package:madar/features/alarms/alarm_scheduler.dart';
import 'package:madar/features/settings/app_settings.dart';
import 'package:madar/features/times/prayer_repository.dart';
import 'package:madar/features/times/prayer_time.dart';
import 'package:madar/features/times/prayers_controller.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fakes.dart';

Future<(ProviderContainer, FakeAlarmScheduler, SharedPreferences)> makeContainer([
  Map<String, Object> initial = const {},
]) async {
  SharedPreferences.setMockInitialValues(initial);
  final prefs = await SharedPreferences.getInstance();
  final scheduler = FakeAlarmScheduler();
  final container = ProviderContainer(
    overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      alarmSchedulerProvider.overrideWithValue(scheduler),
    ],
  );
  addTearDown(container.dispose);
  return (container, scheduler, prefs);
}

String onboarded() => jsonEncode(const AppSettings(onboardingDone: true).toJson());

void main() {
  group('first launch', () {
    test('seeds the six fixed times, sorted, with الشروق alarm off', () async {
      final (c, _, prefs) = await makeContainer();
      final prayers = c.read(prayersProvider);
      expect(prayers.map((p) => p.id), [1, 2, 3, 4, 5, 6]);
      expect(prayers.firstWhere((p) => p.isShuruq).enabled, isFalse);
      expect(prefs.getInt(Storage.kSchemaVersion), Storage.currentSchemaVersion);
      expect(prefs.getString(Storage.kPrayers), isNotNull);
    });

    test('sample times never schedule alarms before onboarding', () async {
      final (c, scheduler, _) = await makeContainer();
      final fajr = c.read(prayersProvider).first;
      await c.read(prayersProvider.notifier).setTime(fajr, 5 * 60 + 10);
      expect(scheduler.syncs, isEmpty);
    });
  });

  group('editing (F2, F4)', () {
    test('a time change is saved at once and alarms are resynced', () async {
      final (c, scheduler, prefs) = await makeContainer({Storage.kSettings: onboarded()});
      final dhuhr = c.read(prayersProvider).firstWhere((p) => p.id == PrayerTime.dhuhrId);
      await c.read(prayersProvider.notifier).setTime(dhuhr, 12 * 60 + 45);

      final saved = jsonDecode(prefs.getString(Storage.kPrayers)!) as List<dynamic>;
      final savedDhuhr = saved.cast<Map<String, dynamic>>().firstWhere((j) => j['id'] == PrayerTime.dhuhrId);
      expect(savedDhuhr['minutes'], 12 * 60 + 45);
      expect(scheduler.syncs, hasLength(1));
      expect(scheduler.syncs.single.firstWhere((p) => p.id == PrayerTime.dhuhrId).minutes, 12 * 60 + 45);
    });

    test('moving a time keeps the list sorted', () async {
      final (c, _, _) = await makeContainer();
      final fajr = c.read(prayersProvider).first;
      await c.read(prayersProvider.notifier).setTime(fajr, 13 * 60);
      expect(c.read(prayersProvider).map((p) => p.id), [2, 3, 1, 4, 5, 6]);
    });

    test('toggling and early offset survive a restart', () async {
      final (c, _, prefs) = await makeContainer();
      final asr = c.read(prayersProvider).firstWhere((p) => p.id == PrayerTime.asrId);
      await c.read(prayersProvider.notifier).setEnabled(asr, false);
      await c.read(prayersProvider.notifier).setEarly(c.read(prayersProvider).firstWhere((p) => p.id == 5), 10);

      final restarted = PrayerRepository(
        storage: Storage(prefs),
        scheduler: const NoopAlarmScheduler(),
        alarmsAllowed: () => false,
      ).load();
      expect(restarted.firstWhere((p) => p.id == PrayerTime.asrId).enabled, isFalse);
      expect(restarted.firstWhere((p) => p.id == PrayerTime.maghribId).earlyMin, 10);
    });
  });

  group('custom times (F3)', () {
    test('adds a custom time, sorted, with an id from 100', () async {
      final (c, _, _) = await makeContainer();
      final added = await c.read(prayersProvider.notifier).addCustom(name: '  الضحى ', minutes: 9 * 60);
      expect(added.id, 100);
      expect(added.name, 'الضحى');
      expect(added.custom, isTrue);
      expect(c.read(prayersProvider).map((p) => p.id), [1, 2, 100, 3, 4, 5, 6]);
    });

    test('rejects an empty name', () async {
      final (c, _, _) = await makeContainer();
      expect(
        () => c.read(prayersProvider.notifier).addCustom(name: '   ', minutes: 100),
        throwsA(isA<AddTimeException>().having((e) => e.error, 'error', AddTimeError.emptyName)),
      );
    });

    test('rejects a duplicate minute', () async {
      final (c, _, _) = await makeContainer();
      expect(
        () => c.read(prayersProvider.notifier).addCustom(name: 'x', minutes: 5 * 60),
        throwsA(isA<AddTimeException>().having((e) => e.error, 'error', AddTimeError.duplicateTime)),
      );
    });

    test('caps custom times at 20', () async {
      final (c, _, _) = await makeContainer();
      final n = c.read(prayersProvider.notifier);
      for (var i = 0; i < PrayerTime.maxCustom; i++) {
        await n.addCustom(name: 'وقت $i', minutes: 20 * 60 + i);
      }
      expect(
        () => n.addCustom(name: 'زائد', minutes: 23 * 60),
        throwsA(isA<AddTimeException>().having((e) => e.error, 'error', AddTimeError.tooMany)),
      );
    });

    test('deletes custom times but never fixed ones', () async {
      final (c, _, _) = await makeContainer();
      final n = c.read(prayersProvider.notifier);
      final added = await n.addCustom(name: 'قيام', minutes: 2 * 60);
      await n.delete(PrayerTime.fajrId);
      expect(c.read(prayersProvider).any((p) => p.id == PrayerTime.fajrId), isTrue);
      await n.delete(added.id);
      expect(c.read(prayersProvider).any((p) => p.id == added.id), isFalse);
      await n.restore(added);
      expect(c.read(prayersProvider).any((p) => p.id == added.id), isTrue);
    });

    test('new ids never reuse a deleted id still higher in the list', () async {
      final (c, _, _) = await makeContainer();
      final n = c.read(prayersProvider.notifier);
      await n.addCustom(name: 'a', minutes: 100);
      final b = await n.addCustom(name: 'b', minutes: 200);
      await n.delete(100);
      final d = await n.addCustom(name: 'd', minutes: 400);
      expect(b.id, 101);
      expect(d.id, 102);
    });
  });

  group('storage robustness', () {
    test('corrupt JSON falls back without crashing and keeps fixed times', () async {
      final (c, _, _) = await makeContainer({
        Storage.kSchemaVersion: 1,
        Storage.kPrayers: '[{"id": 3, "name": "الظهر", "minutes": 760}, {"bad": true}, 7]',
      });
      final prayers = c.read(prayersProvider);
      expect(prayers.map((p) => p.id).toSet(), {1, 2, 3, 4, 5, 6});
      expect(prayers.firstWhere((p) => p.id == 3).minutes, 760);
    });

    test('unreadable JSON reseeds samples', () async {
      final (c, _, _) = await makeContainer({Storage.kSchemaVersion: 1, Storage.kPrayers: '{nope'});
      expect(c.read(prayersProvider), hasLength(6));
    });
  });
}
