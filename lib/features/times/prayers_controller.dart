import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../settings/app_settings.dart';
import 'prayer_repository.dart';
import 'prayer_time.dart';

/// All prayer times, sorted by time of day.
final prayersProvider =
    NotifierProvider<PrayersController, List<PrayerTime>>(PrayersController.new);

class PrayersController extends Notifier<List<PrayerTime>> {
  PrayerRepository get _repo => ref.read(prayerRepositoryProvider);

  @override
  List<PrayerTime> build() => ref.watch(prayerRepositoryProvider).load();

  Future<void> updatePrayer(PrayerTime changed) async {
    // Update the UI at once, then persist.
    state = sortedByTime([for (final p in state) p.id == changed.id ? changed : p]);
    state = await _repo.save(state);
  }

  Future<void> setTime(PrayerTime p, int minutes) => updatePrayer(p.copyWith(minutes: minutes));

  Future<void> setEnabled(PrayerTime p, bool enabled) => updatePrayer(p.copyWith(enabled: enabled));

  Future<void> setEarly(PrayerTime p, int earlyMin) => updatePrayer(p.copyWith(earlyMin: earlyMin));

  /// Throws [AddTimeException] when validation fails.
  Future<PrayerTime> addCustom({required String name, required int minutes}) async {
    final before = state.map((p) => p.id).toSet();
    state = await _repo.addCustom(
      state,
      name: name,
      minutes: minutes,
      sound: ref.read(settingsProvider).defaultSound,
    );
    return state.firstWhere((p) => !before.contains(p.id));
  }

  Future<void> delete(int id) async {
    state = await _repo.delete(state, id);
  }

  /// Restores a deleted custom time (used by the undo snackbar).
  Future<void> restore(PrayerTime p) async {
    if (state.any((e) => e.id == p.id)) return;
    state = await _repo.save([...state, p]);
  }

  AddTimeError? validate({required String name, required int minutes}) =>
      PrayerRepository.validateCustom(state, name: name, minutes: minutes);
}
