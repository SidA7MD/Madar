import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage.dart';

@immutable
class AppSettings {
  const AppSettings({
    this.textScale = 1.0,
    this.alarmSound = '',
    this.alarmSoundTitle = '',
    this.haptics = true,
    this.onboardingDone = false,
  });

  /// Multiplier for adhkar text (base 24, up to about 34).
  final double textScale;

  /// Content URI of the chosen alarm tone; empty follows the phone's alarm tone.
  final String alarmSound;

  /// Name of the chosen tone, shown in Settings.
  final String alarmSoundTitle;
  final bool haptics;

  /// True once the user has confirmed every time. No alarm is scheduled before.
  final bool onboardingDone;

  static const minTextScale = 1.0;
  static const maxTextScale = 1.4;

  bool get usesDeviceSound => alarmSound.isEmpty;

  AppSettings copyWith({
    double? textScale,
    String? alarmSound,
    String? alarmSoundTitle,
    bool? haptics,
    bool? onboardingDone,
  }) =>
      AppSettings(
        textScale: textScale ?? this.textScale,
        alarmSound: alarmSound ?? this.alarmSound,
        alarmSoundTitle: alarmSoundTitle ?? this.alarmSoundTitle,
        haptics: haptics ?? this.haptics,
        onboardingDone: onboardingDone ?? this.onboardingDone,
      );

  Map<String, dynamic> toJson() => {
        'textScale': textScale,
        'alarmSound': alarmSound,
        'alarmSoundTitle': alarmSoundTitle,
        'haptics': haptics,
        'onboardingDone': onboardingDone,
      };

  factory AppSettings.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const AppSettings();
    final scale = j['textScale'];
    String str(String key) => j[key] is String ? j[key] as String : '';
    return AppSettings(
      textScale: scale is num ? scale.toDouble().clamp(minTextScale, maxTextScale) : 1.0,
      alarmSound: str('alarmSound'),
      alarmSoundTitle: str('alarmSoundTitle'),
      haptics: j['haptics'] is bool ? j['haptics'] as bool : true,
      onboardingDone: j['onboardingDone'] is bool ? j['onboardingDone'] as bool : false,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.textScale == textScale &&
      other.alarmSound == alarmSound &&
      other.alarmSoundTitle == alarmSoundTitle &&
      other.haptics == haptics &&
      other.onboardingDone == onboardingDone;

  @override
  int get hashCode => Object.hash(textScale, alarmSound, alarmSoundTitle, haptics, onboardingDone);
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => AppSettings.fromJson(ref.watch(storageProvider).readMap(Storage.kSettings));

  Future<void> update(AppSettings Function(AppSettings) change) async {
    state = change(state);
    await ref.read(storageProvider).writeJson(Storage.kSettings, state.toJson());
  }
}
