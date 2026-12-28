import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../times/prayer_repository.dart';
import '../times/prayers_controller.dart';
import 'alarm_plan.dart';
import 'alarm_scheduler.dart';

/// Route for a notification payload, e.g. `/alarm?p=3&e=0`.
String alarmLocation(String? payload) {
  final parsed = parsePayload(payload);
  if (parsed == null) return '/today';
  return '/alarm?p=${parsed.prayerId}&e=${parsed.early ? 1 : 0}';
}

/// Opened by the alarm, also over the lock screen: prayer name, time, stop.
class AlarmScreen extends ConsumerWidget {
  const AlarmScreen({super.key, required this.prayerId, required this.early});

  /// 0 for the test alarm.
  final int prayerId;
  final bool early;

  int get _notificationId =>
      prayerId == 0 ? testAlarmId : prayerId * 10 + (early ? 1 : 0);

  Future<void> _stop(BuildContext context, WidgetRef ref) async {
    unawaited(HapticFeedback.mediumImpact());
    final scheduler = ref.read(alarmSchedulerProvider);
    await scheduler.stop(_notificationId);
    // Cancelling removed the daily repeat too; rebuild from saved data.
    if (prayerId != 0) {
      await ref
          .read(prayerRepositoryProvider)
          .syncAlarms(ref.read(prayersProvider));
    }
    if (context.mounted) context.go('/today');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prayer = ref
        .watch(prayersProvider)
        .where((p) => p.id == prayerId)
        .firstOrNull;
    final title = prayer?.name ?? 'تنبيه تجريبي';
    final subtitle = prayer == null
        ? 'التنبيهات تعمل'
        : early
        ? 'بعد ${prayer.earlyMin} دقائق'
        : 'حان الآن وقت الصلاة';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _stop(context, ref);
      },
      child: Scaffold(
        backgroundColor: AppColors.night,
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              padding: const EdgeInsetsDirectional.all(Space.xl),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: box.maxHeight - Space.xl * 2,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    children: [
                      const Spacer(),
                      if (prayer != null) PrayerBadge(prayer: prayer, size: 88),
                      const SizedBox(height: Space.xl),
                      Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: readex(
                            40,
                            FontWeight.w600,
                            color: AppColors.gold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: Space.sm),
                      Text(
                        subtitle,
                        style: AppText.body(color: AppColors.sand),
                        textAlign: TextAlign.center,
                      ),
                      if (prayer != null) ...[
                        const SizedBox(height: Space.lg),
                        TimeText(
                          prayer.minutes,
                          style: AppText.countdown().copyWith(fontSize: 48),
                        ),
                      ],
                      const Spacer(flex: 2),
                      SizedBox(
                        width: double.infinity,
                        height: 64,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(Radii.sheet),
                            ),
                            textStyle: readex(20, FontWeight.w600),
                          ),
                          onPressed: () => _stop(context, ref),
                          icon: const Icon(Icons.alarm_off_rounded),
                          label: const Text('إيقاف'),
                        ),
                      ),
                      const SizedBox(height: Space.lg),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Explains why, then asks for the alarm permissions. Returns true when the
/// user went through with it (whatever the OS answered).
Future<bool> explainAndRequestPermissions(
  BuildContext context,
  WidgetRef ref,
) async {
  final go = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.sand,
      title: Text('السماح بالتنبيهات', style: AppText.title()),
      content: Text(
        'ليرنّ مدار عند دخول الوقت حتى والتطبيق مغلق أو الهاتف مقفل، نحتاج إذن الإشعارات وإظهار المنبّه على شاشة القفل.',
        style: AppText.body(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('لاحقًا'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('متابعة'),
        ),
      ],
    ),
  );
  if (go != true) return false;
  await ref.read(alarmPermissionsProvider.notifier).request();
  return true;
}

/// Shown when alarms are on but the OS blocks or weakens them. One issue at a
/// time, most important first, with a button to the screen that fixes it.
class PermissionWarningBanner extends ConsumerWidget {
  const PermissionWarningBanner({super.key});

  static String textFor(AlarmIssue issue) => switch (issue) {
    AlarmIssue.notifications => 'الإشعارات مغلقة، فلن يرنّ أي تنبيه.',
    AlarmIssue.exactAlarms =>
      'التنبيهات الدقيقة غير مسموحة، فقد يتأخر التنبيه.',
    AlarmIssue.battery =>
      'توفير البطارية قد يؤخر التنبيه أو يوقفه. اسمح لمدار بالعمل دون قيود.',
    AlarmIssue.fullScreen =>
      'اسمح بالإشعارات بملء الشاشة ليظهر المنبّه فوق شاشة القفل.',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final issue = ref.watch(alarmPermissionsProvider).firstIssue;
    if (issue == null) return const SizedBox.shrink();
    final critical = issue == AlarmIssue.notifications;
    final color = critical ? AppColors.danger : const Color(0xFF8A6420);
    return Container(
      margin: const EdgeInsetsDirectional.only(bottom: Space.md),
      padding: const EdgeInsetsDirectional.fromSTEB(
        Space.lg,
        Space.md,
        Space.sm,
        Space.md,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(Radii.row),
        border: Border.all(color: color),
      ),
      child: Row(
        children: [
          Icon(
            critical
                ? Icons.notifications_off_rounded
                : Icons.warning_amber_rounded,
            color: color,
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text(
              textFor(issue),
              style: readex(14, FontWeight.w500, color: AppColors.ink),
            ),
          ),
          TextButton(
            onPressed: () => fixAlarmIssue(ref, issue),
            child: const Text('إصلاح'),
          ),
        ],
      ),
    );
  }
}

/// Opens the screen that fixes [issue]. If the notification prompt is no
/// longer shown by the OS, opens the app's settings instead.
Future<void> fixAlarmIssue(WidgetRef ref, AlarmIssue issue) async {
  final scheduler = ref.read(alarmSchedulerProvider);
  final perms = ref.read(alarmPermissionsProvider.notifier);
  await scheduler.fix(issue);
  await perms.refresh();
  if (issue == AlarmIssue.notifications &&
      !ref.read(alarmPermissionsProvider).notifications) {
    await ref.read(openSettingsProvider)();
  }
}

/// Opens the system settings page for this app. Overridden in tests.
final openSettingsProvider = Provider<Future<void> Function()>(
  (ref) => () async {
    await openAppSettings();
  },
);
