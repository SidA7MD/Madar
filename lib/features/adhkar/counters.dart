import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/storage.dart';
import '../../core/time_utils.dart';
import '../today/clock.dart';

/// Counts by dhikr id for one day.
@immutable
class Counters {
  const Counters({required this.date, required this.counts});

  /// `yyyy-mm-dd` the counts belong to.
  final String date;
  final Map<String, int> counts;

  int of(String id) => counts[id] ?? 0;

  Map<String, dynamic> toJson() => {'date': date, 'counts': counts};

  factory Counters.fromJson(Map<String, dynamic>? j, String today) {
    if (j == null || j['date'] != today) return Counters(date: today, counts: const {});
    final raw = j['counts'];
    return Counters(
      date: today,
      counts: {
        if (raw is Map)
          for (final e in raw.entries)
            if (e.key is String && e.value is int) e.key as String: e.value as int,
      },
    );
  }
}

final countersProvider = NotifierProvider<CountersController, Counters>(CountersController.new);

class CountersController extends Notifier<Counters> {
  String _today() => TimeUtils.dateKey(ref.read(nowFnProvider)());

  @override
  Counters build() => Counters.fromJson(ref.watch(storageProvider).readMap(Storage.kCounters), _today());

  /// Starts a new day when the stored date is not today.
  void _rollOver() {
    final today = _today();
    if (state.date != today) state = Counters(date: today, counts: const {});
  }

  /// Adds one, never above [max]. Returns the new count.
  int increment(String id, int max) {
    _rollOver();
    final next = (state.of(id) + 1).clamp(0, max);
    _set(id, next);
    return next;
  }

  void reset(String id) {
    _rollOver();
    _set(id, 0);
  }

  void resetAll(Iterable<String> ids) {
    _rollOver();
    final counts = Map.of(state.counts)..removeWhere((k, _) => ids.contains(k));
    state = Counters(date: state.date, counts: counts);
    _save();
  }

  /// Called when the tab is shown, so yesterday's counts disappear.
  void refreshDay() {
    final before = state.date;
    _rollOver();
    if (state.date != before) _save();
  }

  void _set(String id, int value) {
    state = Counters(date: state.date, counts: {...state.counts, id: value});
    _save();
  }

  void _save() => ref.read(storageProvider).writeJson(Storage.kCounters, state.toJson());
}
