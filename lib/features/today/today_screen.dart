import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../../core/time_utils.dart';
import '../alarms/alarm_screen.dart';
import '../settings/app_settings.dart';
import '../times/prayer_time.dart';
import '../times/prayers_controller.dart';
import 'clock.dart';
import 'day_arc.dart';
import 'next_prayer.dart';

class TodayScreen extends ConsumerWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prayers = ref.watch(prayersProvider);
    final now = ref.watch(minuteProvider);
    final next = ref.watch(nextPrayerProvider);
    final onboarded = ref.watch(settingsProvider.select((s) => s.onboardingDone));

    // One scroll view so a large system text size never clips the header.
    return Scaffold(
      backgroundColor: AppColors.night,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _TopBar(now: now),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(horizontal: Space.lg),
                    child: DayArc(prayers: prayers, now: now, nextId: next?.prayer.id),
                  ),
                  if (next != null) _NextPrayerHeader(next: next),
                  const SizedBox(height: Space.xl),
                ],
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Container(
                decoration: const BoxDecoration(
                  color: AppColors.sand,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
                ),
                padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.xl, Space.lg, Space.xl),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!onboarded) const _SampleTimesBanner() else const PermissionWarningBanner(),
                    for (final p in prayers)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(bottom: Space.sm),
                        child: _PrayerRow(prayer: p, isNext: p.id == next?.prayer.id),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    // Western digits everywhere in the app, whatever the locale data says.
    final date = (DateFormat('EEEE، d MMMM', 'ar')..useNativeDigits = false).format(now);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.xl, Space.sm, Space.sm, 0),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text('اليوم', style: AppText.title(color: AppColors.sand))),
                Text(date, style: AppText.caption(color: AppColors.mutedDark)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'الإعدادات',
            onPressed: () => context.push('/settings'),
            icon: const Icon(Icons.settings_outlined, color: AppColors.sand),
          ),
        ],
      ),
    );
  }
}

class _NextPrayerHeader extends StatelessWidget {
  const _NextPrayerHeader({required this.next});

  final NextPrayer next;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          next.tomorrow ? 'الصلاة القادمة · غدًا' : 'الصلاة القادمة',
          style: AppText.caption(color: AppColors.mutedDark),
        ),
        const SizedBox(height: Space.xs),
        Text(next.prayer.name, style: readex(26, FontWeight.w600, color: AppColors.gold)),
        _Countdown(at: next.at),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('عند ', style: AppText.caption(color: AppColors.mutedDark)),
            TimeText(next.prayer.minutes, style: AppText.time(color: AppColors.mutedDark, size: 13)),
          ],
        ),
      ],
    );
  }
}

/// The only widget that rebuilds every second.
class _Countdown extends ConsumerWidget {
  const _Countdown({required this.at});

  final DateTime at;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(clockProvider).value ?? ref.read(nowFnProvider)();
    final left = at.difference(now);
    return Semantics(
      liveRegion: false,
      label: TimeUtils.remainingLabel(left),
      excludeSemantics: true,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(ltr(TimeUtils.countdown(left)), style: AppText.countdown(), maxLines: 1),
      ),
    );
  }
}

class _SampleTimesBanner extends StatelessWidget {
  const _SampleTimesBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: Space.md),
      padding: const EdgeInsetsDirectional.all(Space.lg),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(Radii.row),
        border: Border.all(color: AppColors.gold),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: AppColors.ink),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text(
              'هذه أوقات تجريبية والتنبيهات متوقفة. راجع أوقات مدينتك وأكّدها.',
              style: readex(14, FontWeight.w500, color: AppColors.ink),
            ),
          ),
          TextButton(
            onPressed: () => context.go('/times'),
            child: const Text('مراجعة'),
          ),
        ],
      ),
    );
  }
}

class _PrayerRow extends ConsumerWidget {
  const _PrayerRow({required this.prayer, required this.isNext});

  final PrayerTime prayer;
  final bool isNext;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AnimatedContainer(
      duration: Motion.normal,
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsetsDirectional.fromSTEB(Space.md, Space.sm, Space.xs, Space.sm),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(Radii.row),
        border: Border.all(
          color: isNext ? AppColors.gold : AppColors.borderLight,
          width: isNext ? 2 : 1,
        ),
      ),
      child: Row(
        children: [
          PrayerBadge(prayer: prayer),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(prayer.name, style: AppText.body()),
                if (isNext) Text('القادمة', style: readex(12, FontWeight.w600, color: const Color(0xFF8A6420))),
              ],
            ),
          ),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: TimeText(prayer.minutes, style: AppText.time(size: 17)),
            ),
          ),
          IconButton(
            tooltip: prayer.enabled ? 'إيقاف تنبيه ${prayer.name}' : 'تشغيل تنبيه ${prayer.name}',
            onPressed: () => ref.read(prayersProvider.notifier).setEnabled(prayer, !prayer.enabled),
            icon: BellIcon(enabled: prayer.enabled),
          ),
        ],
      ),
    );
  }
}
