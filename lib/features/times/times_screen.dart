import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../alarms/alarm_screen.dart';
import '../settings/app_settings.dart';
import 'add_time_sheet.dart';
import 'prayer_repository.dart';
import 'prayer_time.dart';
import 'prayers_controller.dart';

class TimesScreen extends ConsumerStatefulWidget {
  const TimesScreen({super.key});

  @override
  ConsumerState<TimesScreen> createState() => _TimesScreenState();
}

class _TimesScreenState extends ConsumerState<TimesScreen> {
  int? _expandedId;

  @override
  Widget build(BuildContext context) {
    final prayers = ref.watch(prayersProvider);
    final onboarded = ref.watch(settingsProvider.select((s) => s.onboardingDone));
    final customCount = prayers.where((p) => p.custom).length;
    final canAdd = customCount < PrayerTime.maxCustom;

    return SheetScaffold(
      header: TabHeader(
        title: 'الأوقات',
        subtitle: 'اضبط وقت كل صلاة كما في مدينتك',
        trailing: IconButton(
          tooltip: 'إضافة وقت',
          onPressed: canAdd ? () => showAddTimeSheet(context) : null,
          icon: const Icon(Icons.add_circle_outline_rounded, color: AppColors.gold, size: 28),
        ),
      ),
      sheet: ListView.builder(
        padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.xl, Space.lg, 96),
        itemCount: prayers.length + (onboarded ? 0 : 1) + 1,
        itemBuilder: (context, i) {
          if (!onboarded) {
            if (i == 0) return const _ConfirmTimesCard();
            i -= 1;
          }
          if (i == prayers.length) {
            return _AddButton(enabled: canAdd, customCount: customCount);
          }
          final p = prayers[i];
          return Padding(
            padding: const EdgeInsetsDirectional.only(bottom: Space.sm),
            child: PrayerEditorRow(
              key: ValueKey(p.id),
              prayer: p,
              expanded: _expandedId == p.id,
              onToggle: () => setState(() => _expandedId = _expandedId == p.id ? null : p.id),
            ),
          );
        },
      ),
    );
  }
}

/// Shown until the user confirms the sample times. Until then no alarm rings.
class _ConfirmTimesCard extends ConsumerWidget {
  const _ConfirmTimesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: Space.lg),
      padding: const EdgeInsetsDirectional.all(Space.lg),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(Radii.row),
        border: Border.all(color: AppColors.gold),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('أوقات تجريبية', style: AppText.body()),
          const SizedBox(height: Space.xs),
          Text(
            'عدّل كل وقت ليطابق مدينتك، ثم أكّد. لن يرنّ أي تنبيه قبل التأكيد.',
            style: readex(14, FontWeight.w400, color: AppColors.ink),
          ),
          const SizedBox(height: Space.md),
          FilledButton.icon(
            onPressed: () async {
              // Explain, then ask for the alarm permissions. The times are
              // confirmed either way; a banner shows if alarms are blocked.
              await explainAndRequestPermissions(context, ref);
              await ref.read(settingsProvider.notifier).update((s) => s.copyWith(onboardingDone: true));
              await ref.read(prayerRepositoryProvider).syncAlarms(ref.read(prayersProvider));
            },
            icon: const Icon(Icons.check_rounded),
            label: const Text('راجعت الأوقات وهي صحيحة'),
          ),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.enabled, required this.customCount});

  final bool enabled;
  final int customCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: Space.sm),
      child: Column(
        children: [
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(52),
              foregroundColor: AppColors.ink,
              side: const BorderSide(color: AppColors.borderLight),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.row)),
            ),
            onPressed: enabled ? () => showAddTimeSheet(context) : null,
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة وقت خاص'),
          ),
          if (!enabled)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: Space.sm),
              child: Text(
                'بلغت الحد الأقصى (${PrayerTime.maxCustom}) من الأوقات الخاصة',
                style: AppText.caption(),
              ),
            ),
        ],
      ),
    );
  }
}

/// Expandable row: name, time and switch; expanded it shows the time picker,
/// the early alert chips and, for custom times, delete.
class PrayerEditorRow extends ConsumerWidget {
  const PrayerEditorRow({
    super.key,
    required this.prayer,
    required this.expanded,
    required this.onToggle,
  });

  final PrayerTime prayer;
  final bool expanded;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(prayersProvider.notifier);

    return AnimatedContainer(
      duration: Motion.normal,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(Radii.row),
        border: Border.all(color: expanded ? AppColors.ink : AppColors.borderLight),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(Radii.row),
              onTap: onToggle,
              child: Semantics(
                button: true,
                expanded: expanded,
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(Space.md, Space.sm, Space.xs, Space.sm),
                  child: Row(
                    children: [
                      PrayerBadge(prayer: prayer),
                      const SizedBox(width: Space.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(prayer.name, style: AppText.body()),
                            Row(
                              children: [
                                BellIcon(enabled: prayer.enabled, size: 14, color: AppColors.mutedLight),
                                const SizedBox(width: Space.xs),
                                Flexible(
                                  child: Text(
                                    _summary(prayer),
                                    style: AppText.caption(),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: TimeText(prayer.minutes, style: AppText.time(size: 18)),
                        ),
                      ),
                      Switch(
                        value: prayer.enabled,
                        onChanged: (v) => controller.setEnabled(prayer, v),
                        // Screen readers read the name with the switch.
                        thumbIcon: WidgetStateProperty.resolveWith(
                          (s) => Icon(
                            s.contains(WidgetState.selected) ? Icons.notifications_active : Icons.notifications_off,
                            size: 14,
                            color: s.contains(WidgetState.selected) ? AppColors.gold : AppColors.mutedLight,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: Motion.normal,
              curve: Curves.easeOutCubic,
              alignment: AlignmentDirectional.topCenter,
              child: expanded ? _Details(prayer: prayer) : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }

  static String _summary(PrayerTime p) {
    if (!p.enabled) return 'التنبيه متوقف';
    if (p.earlyMin == 0) return 'تنبيه عند الوقت';
    return 'تنبيه قبل ${p.earlyMin} دقائق وعند الوقت';
  }
}

class _Details extends ConsumerWidget {
  const _Details({required this.prayer});

  final PrayerTime prayer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(prayersProvider.notifier);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, 0, Space.lg, Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(color: AppColors.borderLight, height: 1),
          const SizedBox(height: Space.md),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              foregroundColor: AppColors.ink,
              side: const BorderSide(color: AppColors.borderLight),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.chip)),
            ),
            onPressed: () async {
              final picked = await pickTime(context, prayer.minutes);
              if (picked != null && picked != prayer.minutes) {
                unawaited(HapticFeedback.selectionClick());
                await controller.setTime(prayer, picked);
              }
            },
            icon: const Icon(Icons.schedule_rounded),
            label: Text('تغيير الوقت', style: readex(14, FontWeight.w600)),
          ),
          const SizedBox(height: Space.lg),
          Text('التنبيه المبكر', style: AppText.caption()),
          const SizedBox(height: Space.sm),
          Wrap(
            spacing: Space.sm,
            runSpacing: Space.sm,
            children: [
              for (final m in PrayerTime.earlyOptions)
                ChoiceChip(
                  label: Text(m == 0 ? 'بدون' : '$m د'),
                  tooltip: m == 0 ? 'بدون تنبيه مبكر' : 'قبل $m دقائق',
                  selected: prayer.earlyMin == m,
                  showCheckmark: false,
                  selectedColor: AppColors.gold,
                  backgroundColor: AppColors.sand,
                  side: BorderSide(color: prayer.earlyMin == m ? AppColors.gold : AppColors.borderLight),
                  labelStyle: readex(14, prayer.earlyMin == m ? FontWeight.w600 : FontWeight.w500, color: AppColors.ink),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.chip)),
                  onSelected: prayer.enabled ? (_) => controller.setEarly(prayer, m) : null,
                ),
            ],
          ),
          if (!prayer.enabled)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: Space.sm),
              child: Text('شغّل التنبيه لاختيار تنبيه مبكر', style: AppText.caption()),
            ),
          if (prayer.custom) ...[
            const SizedBox(height: Space.lg),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                onPressed: () => _delete(context, ref),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('حذف هذا الوقت'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final controller = ref.read(prayersProvider.notifier);
    final removed = prayer;
    await controller.delete(removed.id);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('حُذف «${removed.name}»'),
          action: SnackBarAction(
            label: 'تراجع',
            textColor: AppColors.gold,
            onPressed: () => controller.restore(removed),
          ),
        ),
      );
  }
}

/// Material time picker returning minutes after midnight.
Future<int?> pickTime(BuildContext context, int initialMinutes) async {
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: initialMinutes ~/ 60, minute: initialMinutes % 60),
    initialEntryMode: TimePickerEntryMode.dial,
    helpText: 'اختر الوقت',
    cancelText: 'إلغاء',
    confirmText: 'حفظ',
  );
  return t == null ? null : t.hour * 60 + t.minute;
}
