import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../alarms/alarm_scheduler.dart';
import '../alarms/alarm_screen.dart';
import 'app_settings.dart';

/// Alarm test and help, haptics, adhkar text size. Sound choice comes in Phase 6.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);

    return SheetScaffold(
      header: TabHeader(
        title: 'الإعدادات',
        // arrow_back is mirrored in RTL, so it points right, at the start.
        leading: IconButton(
          tooltip: 'رجوع',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: const Icon(Icons.arrow_back_rounded, color: AppColors.sand),
        ),
      ),
      sheet: ListView(
        padding: const EdgeInsetsDirectional.all(Space.lg),
        children: [
          const PermissionWarningBanner(),
          const _AlarmCard(),
          const SizedBox(height: Space.sm),
          _Card(
            child: SwitchListTile(
              value: settings.haptics,
              onChanged: (v) => controller.update((s) => s.copyWith(haptics: v)),
              title: Text('الاهتزاز عند العدّ', style: AppText.body()),
            ),
          ),
          const SizedBox(height: Space.sm),
          _Card(
            child: Padding(
              padding: const EdgeInsetsDirectional.all(Space.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('حجم خط الأذكار', style: AppText.body()),
                  Slider(
                    value: settings.textScale,
                    min: AppSettings.minTextScale,
                    max: AppSettings.maxTextScale,
                    divisions: 6,
                    activeColor: AppColors.ink,
                    inactiveColor: AppColors.borderLight,
                    label: '${(22 * settings.textScale).round()}',
                    onChanged: (v) => controller.update((s) => s.copyWith(textScale: v)),
                  ),
                  Text(
                    'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
                    style: TextStyle(
                      fontFamily: adhkarFont,
                      fontSize: 22 * settings.textScale,
                      height: 1.9,
                      color: AppColors.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AlarmCard extends ConsumerWidget {
  const _AlarmCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _Card(
      child: Padding(
        padding: const EdgeInsetsDirectional.all(Space.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('التنبيهات', style: AppText.body()),
            const SizedBox(height: Space.xs),
            Text(
              'جرّب التنبيه ثم أغلق التطبيق واقفل الهاتف. إن لم يرنّ فراجع النصائح أدناه.',
              style: AppText.caption(),
            ),
            const SizedBox(height: Space.md),
            FilledButton.icon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                var perms = ref.read(alarmPermissionsProvider);
                if (!perms.notifications) {
                  perms = await ref.read(alarmPermissionsProvider.notifier).request();
                }
                if (!perms.notifications) {
                  messenger.showSnackBar(const SnackBar(content: Text('اسمح بالإشعارات أولًا')));
                  return;
                }
                await ref.read(alarmSchedulerProvider).scheduleTest();
                messenger.showSnackBar(const SnackBar(content: Text('سيرنّ التنبيه بعد دقيقة')));
              },
              icon: const Icon(Icons.alarm_rounded),
              label: const Text('تجربة التنبيه بعد دقيقة'),
            ),
            const SizedBox(height: Space.lg),
            Text('إن لم يرنّ التنبيه', style: readex(14, FontWeight.w600, color: AppColors.ink)),
            const SizedBox(height: Space.xs),
            for (final tip in const [
              'اجعل مدار «غير مقيّد» في إعدادات البطارية، وفي سامسونج أضفه إلى «التطبيقات التي لا تدخل في وضع السكون».',
              'الوضع الصامت أو «عدم الإزعاج» قد يكتم الصوت.',
              'اسمح بإظهار الإشعارات بملء الشاشة ليظهر المنبّه فوق شاشة القفل.',
            ])
              Padding(
                padding: const EdgeInsetsDirectional.only(top: Space.xs),
                child: Text('• $tip', style: readex(13, FontWeight.w400, color: AppColors.mutedLight, height: 1.6)),
              ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () => ref.read(openSettingsProvider)(),
                child: const Text('فتح إعدادات التطبيق'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.row),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}
