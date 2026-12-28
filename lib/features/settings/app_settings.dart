import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage.dart';
import '../times/prayer_time.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.textScale = 1.0,
    this.defaultSound = PrayerTime.defaultSound,
    this.haptics = true,
    this.onboardingDone = false,
  });

  /// Multiplier for adhkar text (base 22, range up to 34).
  final double textScale;
  final String defaultSound;
  final bool haptics;

  /// True once the user has confirmed every time. No alarm is scheduled before.
  final bool onboardingDone;

  static const minTextScale = 1.0;
  static const maxTextScale = 34 / 22;

  AppSettings copyWith({
    double? textScale,
    String? defaultSound,
    bool? haptics,
    bool? onboardingDone,
  }) =>
      AppSettings(
        textScale: textScale ?? this.textScale,
        defaultSound: defaultSound ?? this.defaultSound,
        haptics: haptics ?? this.haptics,
        onboardingDone: onboardingDone ?? this.onboardingDone,
      );

  Map<String, dynamic> toJson() => {
        'textScale': textScale,
        'defaultSound': defaultSound,
        'haptics': haptics,
        'onboardingDone': onboardingDone,
      };

  factory AppSettings.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const AppSettings();
    final scale = j['textScale'];
    return AppSettings(
      textScale: scale is num
          ? scale.toDouble().clamp(minTextScale, maxTextScale)
          : 1.0,
      defaultSound: j['defaultSound'] is String
          ? j['defaultSound'] as String
          : PrayerTime.defaultSound,
      haptics: j['haptics'] is bool ? j['haptics'] as bool : true,
      onboardingDone:
          j['onboardingDone'] is bool ? j['onboardingDone'] as bool : false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.textScale == textScale &&
      other.defaultSound == defaultSound &&
      other.haptics == haptics &&
      other.onboardingDone == onboardingDone;

  @override
  int get hashCode => Object.hash(textScale, defaultSound, haptics, onboardingDone);
}

final settingsProvider =
    NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() =>
      AppSettings.fromJson(ref.watch(storageProvider).readMap(Storage.kSettings));

  Future<void> update(AppSettings Function(AppSettings) change) async {
    state = change(state);
    await ref.read(storageProvider).writeJson(Storage.kSettings, state.toJson());
  }
}
