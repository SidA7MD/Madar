import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import 'app_settings.dart';

/// Phase 1 shell. Sound, text size preview and test alarm arrive in Phases 4 and 6.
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
