import 'package:flutter_test/flutter_test.dart';
import 'package:madar/core/time_utils.dart';
import 'package:madar/features/today/day_arc.dart';

void main() {
  group('TimeUtils', () {
    test('normalize wraps into one day', () {
      expect(TimeUtils.normalize(-5), 1435);
      expect(TimeUtils.normalize(1440), 0);
      expect(TimeUtils.normalize(1445), 5);
    });

    test('format12 uses ص and م', () {
      expect(TimeUtils.format12(0), '12:00 ص');
      expect(TimeUtils.format12(5 * 60 + 7), '5:07 ص');
      expect(TimeUtils.format12(12 * 60), '12:00 م');
      expect(TimeUtils.format12(19 * 60 + 35), '7:35 م');
    });

    test('countdown pads and never goes negative', () {
      expect(TimeUtils.countdown(const Duration(hours: 1, minutes: 2, seconds: 3)), '01:02:03');
      expect(TimeUtils.countdown(const Duration(seconds: -4)), '00:00:00');
    });

    test('remainingLabel rounds up to the minute', () {
      expect(TimeUtils.remainingLabel(const Duration(seconds: 30)), 'بعد 1 دقيقة');
      expect(TimeUtils.remainingLabel(const Duration(hours: 2)), 'بعد 2 ساعة');
      expect(TimeUtils.remainingLabel(const Duration(hours: 1, minutes: 5)), 'بعد 1 ساعة و5 دقيقة');
    });

    test('dateKey', () {
      expect(TimeUtils.dateKey(DateTime(2026, 3, 7, 23)), '2026-03-07');
    });
  });

  group('arcProgress', () {
    const fajr = 300, isha = 1175;
    test('maps الفجر to 0 and العشاء to 1', () {
      expect(arcProgress(fajr, fajr, isha), 0);
      expect(arcProgress(isha, fajr, isha), 1);
      expect(arcProgress((fajr + isha) ~/ 2, fajr, isha), closeTo(0.5, 0.01));
    });

    test('clamps to the ends overnight', () {
      expect(arcProgress(60, fajr, isha), 0);
      expect(arcProgress(1400, fajr, isha), 1);
    });

    test('a broken span does not divide by zero', () {
      expect(arcProgress(500, 600, 600), 0);
    });
  });
}
