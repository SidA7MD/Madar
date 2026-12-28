import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../alarms/alarm_scheduler.dart';
import '../alarms/alarm_screen.dart';
import '../times/prayer_repository.dart';
import '../times/prayers_controller.dart';
import 'app_settings.dart';

const appVersion = '1.0.0';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
        padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.xl, Space.lg, Space.xxl),
        children: const [
          PermissionWarningBanner(),
          _GroupTitle('التنبيهات'),
          _AlarmGroup(),
          _GroupTitle('القراءة'),
          _ReadingGroup(),
          _GroupTitle('عن التطبيق'),
          _AboutGroup(),
        ],
      ),
    );
  }
}

class _GroupTitle extends StatelessWidget {
  const _GroupTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.xs, Space.lg, Space.xs, Space.sm),
      child: Semantics(header: true, child: Text(text, style: readex(15, FontWeight.w600))),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.row),
        side: const BorderSide(color: AppColors.borderLight),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: Space.lg, endIndent: Space.lg, color: AppColors.borderLight),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, this.subtitle, this.trailing, this.onTap});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.md, Space.md, Space.md),
          child: Row(
            children: [
              Icon(icon, color: AppColors.ink),
              const SizedBox(width: Space.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: readex(15, FontWeight.w500)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(subtitle!, style: AppText.caption()),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// chevron_right mirrors in RTL and points left: "open".
const _chevron = Icon(Icons.chevron_right_rounded, color: AppColors.mutedLight);

class _AlarmGroup extends ConsumerWidget {
  const _AlarmGroup();

  Future<void> _pickSound(WidgetRef ref) async {
    final picked = await ref.read(alarmSchedulerProvider).pickSound(ref.read(settingsProvider).alarmSound);
    if (picked == null) return;
    await ref.read(settingsProvider.notifier).update(
          (s) => s.copyWith(alarmSound: picked.uri, alarmSoundTitle: picked.title),
        );
    // Every alarm takes the new tone.
    await ref.read(prayerRepositoryProvider).syncAlarms(ref.read(prayersProvider));
  }

  Future<void> _test(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    var perms = ref.read(alarmPermissionsProvider);
    if (!perms.notifications) perms = await ref.read(alarmPermissionsProvider.notifier).request();
    if (!perms.notifications) {
      messenger.showSnackBar(const SnackBar(content: Text('اسمح بالإشعارات أولًا')));
      return;
    }
    await ref.read(alarmSchedulerProvider).scheduleTest(sound: ref.read(settingsProvider).alarmSound);
    messenger.showSnackBar(const SnackBar(content: Text('سيرنّ التنبيه بعد دقيقة، ويمكنك إغلاق التطبيق')));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final android = defaultTargetPlatform == TargetPlatform.android;
    return _Group(
      children: [
        if (android)
          _Row(
            icon: Icons.music_note_rounded,
            title: 'صوت المنبّه',
            subtitle: settings.usesDeviceSound || settings.alarmSoundTitle.isEmpty
                ? 'نغمة المنبّه في الهاتف'
                : settings.alarmSoundTitle,
            trailing: _chevron,
            onTap: () => _pickSound(ref),
          ),
        _Row(
          icon: Icons.alarm_rounded,
          title: 'تجربة التنبيه',
          subtitle: 'يرنّ بعد دقيقة واحدة',
          trailing: _chevron,
          onTap: () => _test(context, ref),
        ),
        _Row(
          icon: Icons.settings_applications_outlined,
          title: 'إعدادات التطبيق في الهاتف',
          subtitle: 'الإشعارات والبطارية والعرض فوق شاشة القفل',
          trailing: _chevron,
          onTap: () => ref.read(openSettingsProvider)(),
        ),
        const _HelpTile(),
      ],
    );
  }
}

class _HelpTile extends StatelessWidget {
  const _HelpTile();

  static const _tips = [
    'اجعل مدار «غير مقيّد» في إعدادات البطارية، وفي سامسونج أضفه إلى «التطبيقات التي لا تدخل في وضع السكون».',
    'المنبّه يرنّ في الوضع الصامت، لكن «عدم الإزعاج» قد يمنعه إن لم يُسمح فيه بالمنبّهات.',
    'اسمح بالإشعارات بملء الشاشة ليظهر المنبّه فوق شاشة القفل.',
    'راجع أوقات الصلاة كل فترة، فهي تتغير خلال السنة.',
  ];

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        leading: const Icon(Icons.help_outline_rounded, color: AppColors.ink),
        title: Text('إن لم يرنّ التنبيه', style: readex(15, FontWeight.w500)),
        iconColor: AppColors.ink,
        collapsedIconColor: AppColors.mutedLight,
        childrenPadding: const EdgeInsetsDirectional.fromSTEB(Space.lg, 0, Space.lg, Space.lg),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final tip in _tips)
            Padding(
              padding: const EdgeInsetsDirectional.only(top: Space.sm),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsetsDirectional.only(top: 9, end: Space.sm),
                    child: CircleAvatar(radius: 2.5, backgroundColor: AppColors.gold),
                  ),
                  Expanded(child: Text(tip, style: readex(14, FontWeight.w400, color: AppColors.ink, height: 1.7))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ReadingGroup extends ConsumerWidget {
  const _ReadingGroup();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final size = (24 * settings.textScale).round();
    return _Group(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.lg, Space.lg, Space.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.format_size_rounded, color: AppColors.ink),
                  const SizedBox(width: Space.lg),
                  Expanded(child: Text('حجم خط الأذكار', style: readex(15, FontWeight.w500))),
                  Text('$size', style: AppText.caption()),
                ],
              ),
              Row(
                children: [
                  const ExcludeSemantics(
                    child: Text('أ', style: TextStyle(fontFamily: adhkarFont, fontSize: 16, color: AppColors.mutedLight)),
                  ),
                  Expanded(
                    child: Slider(
                      value: settings.textScale,
                      min: AppSettings.minTextScale,
                      max: AppSettings.maxTextScale,
                      divisions: 8,
                      activeColor: AppColors.ink,
                      inactiveColor: AppColors.borderLight,
                      semanticFormatterCallback: (v) => 'حجم ${(24 * v).round()}',
                      onChanged: (v) => controller.update((s) => s.copyWith(textScale: v)),
                    ),
                  ),
                  const ExcludeSemantics(
                    child: Text('أ', style: TextStyle(fontFamily: adhkarFont, fontSize: 28, color: AppColors.ink)),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsetsDirectional.all(Space.lg),
                decoration: BoxDecoration(color: AppColors.sand, borderRadius: BorderRadius.circular(Radii.chip)),
                child: Text(
                  'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ، سُبْحَانَ اللَّهِ الْعَظِيمِ',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: adhkarFont, fontSize: 24 * settings.textScale, height: 2, color: AppColors.ink),
                ),
              ),
            ],
          ),
        ),
        SwitchListTile(
          value: settings.haptics,
          onChanged: (v) => controller.update((s) => s.copyWith(haptics: v)),
          secondary: const Icon(Icons.vibration_rounded, color: AppColors.ink),
          title: Text('الاهتزاز عند العدّ', style: readex(15, FontWeight.w500)),
          subtitle: Text('اهتزاز خفيف مع كل عدّة، وأقوى عند الإتمام', style: AppText.caption()),
        ),
      ],
    );
  }
}

class _AboutGroup extends StatelessWidget {
  const _AboutGroup();

  @override
  Widget build(BuildContext context) {
    return const _Group(
      children: [
        _Row(icon: Icons.info_outline_rounded, title: 'مدار', subtitle: 'الإصدار $appVersion'),
        _Row(
          icon: Icons.lock_outline_rounded,
          title: 'الخصوصية',
          subtitle: 'بلا حساب ولا إنترنت ولا تتبّع. كل بياناتك على هاتفك وتُحذف بحذف التطبيق.',
        ),
        _Row(
          icon: Icons.menu_book_outlined,
          title: 'مصدر الأذكار',
          subtitle: '«حصن المسلم» لسعيد بن علي بن وهف القحطاني',
        ),
      ],
    );
  }
}
