import 'package:flutter/material.dart';

import '../core/time_utils.dart';
import '../features/times/prayer_time.dart';
import 'theme.dart';

/// Night header on top, sand sheet below with a 28 radius. Used by every tab.
class SheetScaffold extends StatelessWidget {
  const SheetScaffold({
    super.key,
    required this.header,
    required this.sheet,
    this.floatingActionButton,
  });

  final Widget header;
  final Widget sheet;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.night,
      floatingActionButton: floatingActionButton,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Expanded(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: AppColors.sand,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
                  child: sheet,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Title row used at the top of a tab, on the night background.
class TabHeader extends StatelessWidget {
  const TabHeader({super.key, required this.title, this.subtitle, this.leading, this.trailing});

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.xl, Space.lg, Space.lg, Space.xl),
      child: Row(
        children: [
          ?leading,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(header: true, child: Text(title, style: AppText.title(color: AppColors.sand))),
                if (subtitle != null) ...[
                  const SizedBox(height: Space.xs),
                  Text(subtitle!, style: AppText.caption(color: AppColors.mutedDark)),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

IconData prayerIcon(PrayerTime p) => switch (p.id) {
      PrayerTime.fajrId => Icons.wb_twilight_rounded,
      PrayerTime.shuruqId => Icons.wb_sunny_outlined,
      PrayerTime.dhuhrId => Icons.light_mode_rounded,
      PrayerTime.asrId => Icons.sunny_snowing,
      PrayerTime.maghribId => Icons.nights_stay_outlined,
      PrayerTime.ishaId => Icons.bedtime_rounded,
      _ => Icons.schedule_rounded,
    };

/// Coloured round badge with the prayer's icon.
class PrayerBadge extends StatelessWidget {
  const PrayerBadge({super.key, required this.prayer, this.size = 40});

  final PrayerTime prayer;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = PrayerColors.forId(prayer.id);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          shape: BoxShape.circle,
        ),
        child: Icon(prayerIcon(prayer), color: color, size: size * 0.5),
      ),
    );
  }
}

/// Wraps [s] in LRI ... PDI so bidi never reorders its digits and colons.
final _lri = String.fromCharCode(0x2066);
final _pdi = String.fromCharCode(0x2069);
String ltr(String s) => '$_lri$s$_pdi';

/// A time of day like `5:07 ص`. The clock part is kept left-to-right and the
/// period marker follows it in Arabic reading order.
class TimeText extends StatelessWidget {
  const TimeText(this.minutes, {super.key, this.style, this.showPeriod = true});

  final int minutes;
  final TextStyle? style;
  final bool showPeriod;

  @override
  Widget build(BuildContext context) {
    final clock = ltr(TimeUtils.clock12(minutes));
    return Text(
      showPeriod ? '$clock ${TimeUtils.period(minutes)}' : clock,
      style: style ?? AppText.time(),
      textDirection: TextDirection.rtl,
      semanticsLabel: TimeUtils.format12(minutes),
    );
  }
}

/// A time in a fixed-width column, so the controls after it (bells,
/// switches) line up in a straight column whatever the time's width.
/// It grows with the system text size and shrinks its text if needed.
class TimeColumn extends StatelessWidget {
  const TimeColumn(this.minutes, {super.key, this.size = 17});

  final int minutes;
  final double size;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.textScalerOf(context).scale(size * 5.4).clamp(size * 5.4, size * 8);
    return SizedBox(
      width: width,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: TimeText(minutes, style: AppText.time(size: size)),
      ),
    );
  }
}

/// Bell that shows the alarm state by icon shape as well as colour.
class BellIcon extends StatelessWidget {
  const BellIcon({super.key, required this.enabled, this.color, this.size = 22});

  final bool enabled;
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Icon(
      enabled ? Icons.notifications_active_rounded : Icons.notifications_off_outlined,
      size: size,
      color: color ?? (enabled ? AppColors.ink : AppColors.mutedLight),
    );
  }
}
