import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage.dart';
import '../../core/time_utils.dart';
import '../alarms/alarm_scheduler.dart';
import '../settings/app_settings.dart';
import 'prayer_time.dart';

enum AddTimeError { emptyName, duplicateTime, tooMany }

class AddTimeException implements Exception {
  const AddTimeException(this.error);
  final AddTimeError error;

  String get message => switch (error) {
        AddTimeError.emptyName => 'اكتب اسمًا للوقت',
        AddTimeError.duplicateTime => 'يوجد وقت آخر في هذه الدقيقة',
        AddTimeError.tooMany => 'الحد الأقصى ${PrayerTime.maxCustom} وقتًا مخصصًا',
      };

  @override
  String toString() => 'AddTimeException($error)';
}

final prayerRepositoryProvider = Provider<PrayerRepository>(
  (ref) => PrayerRepository(
    storage: ref.watch(storageProvider),
    scheduler: ref.watch(alarmSchedulerProvider),
    alarmsAllowed: () => ref.read(settingsProvider).onboardingDone,
    alarmSound: () => ref.read(settingsProvider).alarmSound,
  ),
);

/// The only way prayer times are read or changed. Every change saves and then
/// calls [AlarmScheduler.sync].
class PrayerRepository {
  PrayerRepository({
    required this.storage,
    required this.scheduler,
    required this.alarmsAllowed,
    String Function()? alarmSound,
  }) : alarmSound = alarmSound ?? (() => '');

  final Storage storage;
  final AlarmScheduler scheduler;

  /// Sample times must not ring as real ones: alarms are only synced after
  /// onboarding confirmed the times.
  final bool Function() alarmsAllowed;

  /// The chosen alarm tone, passed to every alarm.
  final String Function() alarmSound;

  /// Loads saved prayers, migrating or seeding samples when needed.
  List<PrayerTime> load() {
    final version = storage.schemaVersion;
    final raw = storage.readList(Storage.kPrayers);
    if (version == null || raw == null) {
      final samples = PrayerTime.samples();
      // Fire and forget: the write is tiny and the in-memory list is the truth.
      storage.writeJson(Storage.kPrayers, samples.map((p) => p.toJson()).toList());
      storage.setSchemaVersion(Storage.currentSchemaVersion);
      return sortedByTime(samples);
    }
    final parsed = raw.map(PrayerTime.tryFromJson).whereType<PrayerTime>().toList();
    return sortedByTime(_ensureFixed(_migrate(parsed, version)));
  }

  /// Future schema changes go here, keyed by the stored version.
  List<PrayerTime> _migrate(List<PrayerTime> prayers, int from) {
    if (from < Storage.currentSchemaVersion) {
      storage.setSchemaVersion(Storage.currentSchemaVersion);
    }
    return prayers;
  }

  /// The six fixed times can never be lost, even from corrupted data.
  List<PrayerTime> _ensureFixed(List<PrayerTime> prayers) {
    final ids = prayers.map((p) => p.id).toSet();
    final missing = PrayerTime.samples().where((p) => !ids.contains(p.id));
    return [...prayers, ...missing];
  }

  Future<List<PrayerTime>> save(List<PrayerTime> prayers) async {
    final sorted = sortedByTime(prayers);
    await storage.writeJson(Storage.kPrayers, sorted.map((p) => p.toJson()).toList());
    await syncAlarms(sorted);
    return sorted;
  }

  Future<void> syncAlarms(List<PrayerTime> prayers) async {
    if (!alarmsAllowed()) return;
    await scheduler.sync(prayers, sound: alarmSound());
  }

  Future<List<PrayerTime>> update(List<PrayerTime> current, PrayerTime changed) =>
      save([for (final p in current) p.id == changed.id ? changed : p]);

  /// Validates and adds a custom time. Throws [AddTimeException].
  Future<List<PrayerTime>> addCustom(
    List<PrayerTime> current, {
    required String name,
    required int minutes,
    required String sound,
  }) {
    final error = validateCustom(current, name: name, minutes: minutes);
    if (error != null) throw AddTimeException(error);
    final nextId = current
            .where((p) => p.custom)
            .fold(PrayerTime.firstCustomId - 1, (m, p) => p.id > m ? p.id : m) +
        1;
    final added = PrayerTime(
      id: nextId,
      name: name.trim(),
      minutes: TimeUtils.normalize(minutes),
      enabled: true,
      earlyMin: 0,
      sound: sound,
      custom: true,
    );
    return save([...current, added]);
  }

  static AddTimeError? validateCustom(
    List<PrayerTime> current, {
    required String name,
    required int minutes,
  }) {
    if (name.trim().isEmpty) return AddTimeError.emptyName;
    if (current.where((p) => p.custom).length >= PrayerTime.maxCustom) {
      return AddTimeError.tooMany;
    }
    final m = TimeUtils.normalize(minutes);
    if (current.any((p) => p.minutes == m)) return AddTimeError.duplicateTime;
    return null;
  }

  /// Only custom times can be deleted.
  Future<List<PrayerTime>> delete(List<PrayerTime> current, int id) {
    final target = current.where((p) => p.id == id).firstOrNull;
    if (target == null || !target.custom) return Future.value(current);
    return save(current.where((p) => p.id != id).toList());
  }
}
