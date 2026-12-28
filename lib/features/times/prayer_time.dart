import 'package:flutter/foundation.dart';

import '../../core/time_utils.dart';

@immutable
class PrayerTime {
  const PrayerTime({
    required this.id,
    required this.name,
    required this.minutes,
    required this.enabled,
    required this.earlyMin,
    required this.sound,
    required this.custom,
  });

  /// Fixed: 1-6, custom: 100+.
  final int id;
  final String name;

  /// Minutes after midnight, 0-1439.
  final int minutes;
  final bool enabled;

  /// 0, 5, 10 or 15.
  final int earlyMin;
  final String sound;
  final bool custom;

  static const earlyOptions = [0, 5, 10, 15];
  static const firstCustomId = 100;
  static const maxCustom = 20;
  static const defaultSound = 'adhan_classic';

  // Fixed ids.
  static const fajrId = 1;
  static const shuruqId = 2;
  static const dhuhrId = 3;
  static const asrId = 4;
  static const maghribId = 5;
  static const ishaId = 6;

  /// الشروق is shown and editable but is not a prayer to delete or a default alarm.
  bool get isShuruq => id == shuruqId;

  PrayerTime copyWith({
    String? name,
    int? minutes,
    bool? enabled,
    int? earlyMin,
    String? sound,
  }) {
    return PrayerTime(
      id: id,
      name: name ?? this.name,
      minutes: minutes ?? this.minutes,
      enabled: enabled ?? this.enabled,
      earlyMin: earlyMin ?? this.earlyMin,
      sound: sound ?? this.sound,
      custom: custom,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'minutes': minutes,
        'enabled': enabled,
        'earlyMin': earlyMin,
        'sound': sound,
        'custom': custom,
      };

  /// Returns null for a malformed record instead of throwing, so one bad
  /// entry can never stop the app from starting.
  static PrayerTime? tryFromJson(Map<String, dynamic> j) {
    final id = j['id'];
    final name = j['name'];
    final minutes = j['minutes'];
    if (id is! int || name is! String || minutes is! int) return null;
    final early = j['earlyMin'];
    return PrayerTime(
      id: id,
      name: name,
      minutes: TimeUtils.normalize(minutes),
      enabled: j['enabled'] is bool ? j['enabled'] as bool : true,
      earlyMin: early is int && earlyOptions.contains(early) ? early : 0,
      sound: j['sound'] is String ? j['sound'] as String : defaultSound,
      custom: j['custom'] is bool ? j['custom'] as bool : id >= firstCustomId,
    );
  }

  /// Sample times shown on first launch. They must be confirmed by the user
  /// in onboarding before any alarm is scheduled.
  static List<PrayerTime> samples() => const [
        PrayerTime(id: fajrId, name: 'الفجر', minutes: 5 * 60, enabled: true, earlyMin: 0, sound: defaultSound, custom: false),
        PrayerTime(id: shuruqId, name: 'الشروق', minutes: 6 * 60 + 20, enabled: false, earlyMin: 0, sound: defaultSound, custom: false),
        PrayerTime(id: dhuhrId, name: 'الظهر', minutes: 12 * 60 + 30, enabled: true, earlyMin: 0, sound: defaultSound, custom: false),
        PrayerTime(id: asrId, name: 'العصر', minutes: 15 * 60 + 45, enabled: true, earlyMin: 0, sound: defaultSound, custom: false),
        PrayerTime(id: maghribId, name: 'المغرب', minutes: 18 * 60 + 15, enabled: true, earlyMin: 0, sound: defaultSound, custom: false),
        PrayerTime(id: ishaId, name: 'العشاء', minutes: 19 * 60 + 35, enabled: true, earlyMin: 0, sound: defaultSound, custom: false),
      ];

  @override
  bool operator ==(Object other) =>
      other is PrayerTime &&
      other.id == id &&
      other.name == name &&
      other.minutes == minutes &&
      other.enabled == enabled &&
      other.earlyMin == earlyMin &&
      other.sound == sound &&
      other.custom == custom;

  @override
  int get hashCode =>
      Object.hash(id, name, minutes, enabled, earlyMin, sound, custom);

  @override
  String toString() => 'PrayerTime($id, $name, ${TimeUtils.format12(minutes)})';
}

/// Sorted by time of day, then id for a stable order.
List<PrayerTime> sortedByTime(Iterable<PrayerTime> prayers) =>
    prayers.toList()
      ..sort((a, b) {
        final c = a.minutes.compareTo(b.minutes);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
