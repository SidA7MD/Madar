/// Helpers for times stored as minutes after midnight (0-1439).
abstract final class TimeUtils {
  static const minutesPerDay = 1440;

  static int normalize(int minutes) =>
      ((minutes % minutesPerDay) + minutesPerDay) % minutesPerDay;

  static int fromDateTime(DateTime t) => t.hour * 60 + t.minute;

  /// `5:07 ص` style, 12-hour with an Arabic period marker.
  /// Digits stay Western and the time itself is left-to-right.
  static String format12(int minutes) {
    final m = normalize(minutes);
    final h24 = m ~/ 60;
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    final mm = (m % 60).toString().padLeft(2, '0');
    final period = h24 < 12 ? 'ص' : 'م';
    return '$h12:$mm $period';
  }

  /// Only the clock part, `5:07`.
  static String clock12(int minutes) {
    final m = normalize(minutes);
    final h24 = m ~/ 60;
    final h12 = h24 % 12 == 0 ? 12 : h24 % 12;
    return '$h12:${(m % 60).toString().padLeft(2, '0')}';
  }

  static String period(int minutes) => normalize(minutes) ~/ 60 < 12 ? 'ص' : 'م';

  /// `HH:MM:SS` for the countdown.
  static String countdown(Duration d) {
    final s = d.inSeconds < 0 ? 0 : d.inSeconds;
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(s ~/ 3600)}:${two(s % 3600 ~/ 60)}:${two(s % 60)}';
  }

  /// Spoken-friendly remaining time, used for screen readers.
  static String remainingLabel(Duration d) {
    final totalMin = (d.inSeconds / 60).ceil();
    final h = totalMin ~/ 60;
    final m = totalMin % 60;
    if (h == 0) return 'بعد $m دقيقة';
    if (m == 0) return 'بعد $h ساعة';
    return 'بعد $h ساعة و$m دقيقة';
  }

  static DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

  static String dateKey(DateTime t) =>
      '${t.year.toString().padLeft(4, '0')}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
}
