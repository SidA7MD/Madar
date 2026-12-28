import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../times/prayers_controller.dart';
import 'next_prayer.dart';

/// Source of "now". Overridden in tests.
final nowFnProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The one timer in the app: ticks every second, aligned to the second.
/// Only the countdown watches it directly.
final clockProvider = StreamProvider<DateTime>((ref) {
  final now = ref.watch(nowFnProvider);
  final controller = StreamController<DateTime>();
  Timer? timer;

  void tick() {
    final t = now();
    controller.add(t);
    timer = Timer(Duration(milliseconds: 1000 - t.millisecond), tick);
  }

  tick();
  ref.onDispose(() {
    timer?.cancel();
    controller.close();
  });
  return controller.stream;
});

/// Now, truncated to the minute. Rebuilds listeners once a minute.
final minuteProvider = Provider<DateTime>((ref) {
  final fallback = ref.watch(nowFnProvider);
  return ref.watch(
    clockProvider.select((v) {
      final d = v.value ?? fallback();
      return DateTime(d.year, d.month, d.day, d.hour, d.minute);
    }),
  );
});

final nextPrayerProvider = Provider<NextPrayer?>((ref) {
  final prayers = ref.watch(prayersProvider);
  // At 5:00:xx a 5:00 prayer has started, so the truncated minute is enough.
  return computeNextPrayer(prayers, ref.watch(minuteProvider));
});
