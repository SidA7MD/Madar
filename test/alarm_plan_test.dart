import 'package:flutter_test/flutter_test.dart';
import 'package:madar/features/alarms/alarm_plan.dart';
import 'package:madar/features/alarms/alarm_screen.dart';
import 'package:madar/features/times/prayer_time.dart';

PrayerTime custom(int id, int minutes, {int early = 0, bool enabled = true}) => PrayerTime(
      id: id,
      name: 'وقت $id',
      minutes: minutes,
      enabled: enabled,
      earlyMin: early,
      sound: PrayerTime.defaultSound,
      custom: true,
    );

void main() {
  group('planAlarms', () {
    test('one alarm per enabled prayer; الشروق is off by default (F4)', () {
      final plan = planAlarms(PrayerTime.samples());
      expect(plan.map((a) => a.id), [10, 30, 40, 50, 60]);
      expect(plan.every((a) => !a.early), isTrue);
    });

    test('an early alert adds a second alarm at the offset (F5)', () {
      final prayers = [PrayerTime.samples()[0].copyWith(earlyMin: 10)];
      final plan = planAlarms(prayers);
      expect(plan.map((a) => (a.id, a.minutes, a.early)), [(10, 300, false), (11, 290, true)]);
    });

    test('early offset wraps across midnight', () {
      final plan = planAlarms([custom(100, 5, early: 15)]);
      expect(plan.last.minutes, 23 * 60 + 50);
      expect(plan.last.early, isTrue);
    });

    test('disabled prayers schedule nothing', () {
      expect(planAlarms([custom(100, 60, early: 5, enabled: false)]), isEmpty);
    });

    test('worst case stays under the iOS limit of 64', () {
      final all = [
        for (final p in PrayerTime.samples()) p.copyWith(enabled: true, earlyMin: 15),
        for (var i = 0; i < PrayerTime.maxCustom; i++) custom(100 + i, 1000 + i, early: 5),
      ];
      final plan = planAlarms(all);
      expect(plan.length, 52);
      expect(plan.map((a) => a.id).toSet().length, 52, reason: 'ids must be unique');
      expect(plan.any((a) => a.id == testAlarmId), isFalse);
    });
  });

  group('payload', () {
    test('round-trips through the notification', () {
      final a = planAlarms([custom(104, 600, early: 5)]).last;
      expect(parsePayload(a.payload), (prayerId: 104, early: true));
      expect(alarmLocation(a.payload), '/alarm?p=104&e=1');
    });

    test('bad payloads go home', () {
      expect(parsePayload(null), isNull);
      expect(parsePayload('x|1'), isNull);
      expect(alarmLocation('nonsense'), '/today');
    });
  });

  group('nextOccurrence', () {
    test('later today', () {
      expect(nextOccurrence(15 * 60, DateTime(2026, 12, 28, 13)), DateTime(2026, 12, 28, 15));
    });

    test('already passed or exactly now is tomorrow', () {
      expect(nextOccurrence(5 * 60, DateTime(2026, 12, 31, 6)), DateTime(2027, 1, 1, 5));
      expect(nextOccurrence(5 * 60, DateTime(2026, 12, 28, 5)), DateTime(2026, 12, 29, 5));
    });
  });
}
