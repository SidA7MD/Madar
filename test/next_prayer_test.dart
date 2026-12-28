import 'package:flutter_test/flutter_test.dart';
import 'package:madar/features/times/prayer_time.dart';
import 'package:madar/features/today/next_prayer.dart';

void main() {
  // Samples: الفجر 5:00, الشروق 6:20, الظهر 12:30, العصر 15:45, المغرب 18:15, العشاء 19:35.
  final prayers = PrayerTime.samples();

  NextPrayer next(DateTime now) => computeNextPrayer(prayers, now)!;

  group('computeNextPrayer', () {
    test('before الفجر the next prayer is today’s الفجر', () {
      final n = next(DateTime(2026, 12, 28, 3, 10));
      expect(n.prayer.id, PrayerTime.fajrId);
      expect(n.tomorrow, isFalse);
      expect(n.at, DateTime(2026, 12, 28, 5, 0));
      expect(n.remaining(DateTime(2026, 12, 28, 3, 10)), const Duration(hours: 1, minutes: 50));
    });

    test('at midnight the next prayer is the same day’s الفجر', () {
      final n = next(DateTime(2026, 12, 29));
      expect(n.prayer.id, PrayerTime.fajrId);
      expect(n.at, DateTime(2026, 12, 29, 5, 0));
      expect(n.tomorrow, isFalse);
    });

    test('between prayers it picks the following one, including الشروق', () {
      expect(next(DateTime(2026, 12, 28, 5, 30)).prayer.id, PrayerTime.shuruqId);
      expect(next(DateTime(2026, 12, 28, 13, 0)).prayer.id, PrayerTime.asrId);
    });

    test('disabled prayers still count as next', () {
      final disabled = [for (final p in prayers) p.copyWith(enabled: false)];
      expect(computeNextPrayer(disabled, DateTime(2026, 12, 28, 13, 0))!.prayer.id, PrayerTime.asrId);
    });

    test('once a prayer’s minute starts, it is no longer next', () {
      expect(next(DateTime(2026, 12, 28, 4, 59, 59)).prayer.id, PrayerTime.fajrId);
      expect(next(DateTime(2026, 12, 28, 5, 0)).prayer.id, PrayerTime.shuruqId);
      expect(next(DateTime(2026, 12, 28, 5, 0, 30)).prayer.id, PrayerTime.shuruqId);
    });

    test('after العشاء it rolls over to tomorrow’s الفجر', () {
      final n = next(DateTime(2026, 12, 28, 19, 35));
      expect(n.prayer.id, PrayerTime.fajrId);
      expect(n.tomorrow, isTrue);
      expect(n.at, DateTime(2026, 12, 29, 5, 0));
    });

    test('rollover at 23:59 crosses into the next month and year', () {
      final now = DateTime(2026, 12, 31, 23, 59);
      final n = next(now);
      expect(n.at, DateTime(2027, 1, 1, 5, 0));
      expect(n.remaining(now), const Duration(hours: 5, minutes: 1));
    });

    test('a custom time after العشاء comes before the rollover', () {
      final withNight = [
        ...prayers,
        const PrayerTime(id: 100, name: 'قيام الليل', minutes: 23 * 60, enabled: true, earlyMin: 0, sound: 'x', custom: true),
      ];
      expect(computeNextPrayer(withNight, DateTime(2026, 12, 28, 20, 0))!.prayer.id, 100);
    });

    test('a custom time before الفجر is tomorrow’s first time', () {
      final withEarly = [
        ...prayers,
        const PrayerTime(id: 100, name: 'السحر', minutes: 3 * 60 + 30, enabled: true, earlyMin: 0, sound: 'x', custom: true),
      ];
      final n = computeNextPrayer(withEarly, DateTime(2026, 12, 28, 21, 0))!;
      expect(n.prayer.id, 100);
      expect(n.at, DateTime(2026, 12, 29, 3, 30));
    });

    test('returns null with no times', () {
      expect(computeNextPrayer(const [], DateTime(2026)), isNull);
    });
  });

  group('computeCurrentPrayer', () {
    test('before الفجر the current time is yesterday’s last one', () {
      expect(computeCurrentPrayer(prayers, DateTime(2026, 12, 28, 2))!.id, PrayerTime.ishaId);
    });

    test('during the day it is the latest started time', () {
      expect(computeCurrentPrayer(prayers, DateTime(2026, 12, 28, 12, 30))!.id, PrayerTime.dhuhrId);
    });
  });
}
