import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../times/prayer_time.dart';

/// Position on the arc for [minutes]: 0 at الفجر (right end), 1 at العشاء
/// (left end). Times outside the span, overnight, are clamped to the ends.
double arcProgress(int minutes, int fajr, int isha) {
  final span = isha - fajr;
  if (span <= 0) return 0;
  return ((minutes - fajr) / span).clamp(0.0, 1.0);
}

/// Half ellipse from الفجر to العشاء, right to left, with a dot per time,
/// the traveled part in gold and a dot for now.
class DayArc extends StatelessWidget {
  const DayArc({super.key, required this.prayers, required this.now, this.nextId});

  final List<PrayerTime> prayers;
  final DateTime now;
  final int? nextId;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: Semantics(
        label: 'مسار اليوم من الفجر إلى العشاء',
        child: AspectRatio(
          aspectRatio: 2.4,
          child: CustomPaint(
            painter: DayArcPainter(
              prayers: prayers,
              nowMinutes: now.hour * 60 + now.minute,
              nextId: nextId,
              textDirection: Directionality.of(context),
            ),
          ),
        ),
      ),
    );
  }
}

class DayArcPainter extends CustomPainter {
  DayArcPainter({
    required this.prayers,
    required this.nowMinutes,
    required this.nextId,
    required this.textDirection,
  });

  final List<PrayerTime> prayers;
  final int nowMinutes;
  final int? nextId;
  final TextDirection textDirection;

  int get _fajr => prayers.firstWhere((p) => p.id == PrayerTime.fajrId, orElse: () => PrayerTime.samples()[0]).minutes;
  int get _isha => prayers.firstWhere((p) => p.id == PrayerTime.ishaId, orElse: () => PrayerTime.samples()[5]).minutes;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 16.0;
    final cx = size.width / 2;
    // Leave room under the horizon for the end labels.
    final baseY = size.height - 30;
    final rx = size.width / 2 - pad;
    final ry = baseY - pad;

    // Right-to-left: t = 0 sits on the right end, t = 1 on the left end.
    Offset at(double t) {
      final theta = math.pi * t;
      return Offset(cx + rx * math.cos(theta), baseY - ry * math.sin(theta));
    }

    final rect = Rect.fromCenter(center: Offset(cx, baseY), width: rx * 2, height: ry * 2);

    // Horizon.
    final horizon = Paint()
      ..color = AppColors.borderDark
      ..strokeWidth = 1;
    canvas.drawLine(Offset(pad / 2, baseY), Offset(size.width - pad / 2, baseY), horizon);

    // Full arc. Canvas angles grow clockwise from +x, so the upper half runs
    // from 0 to -pi.
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..color = AppColors.borderDark;
    canvas.drawArc(rect, 0, -math.pi, false, track);

    final fajr = _fajr;
    final isha = _isha;
    final nowT = arcProgress(nowMinutes, fajr, isha);

    // Traveled part.
    if (nowT > 0) {
      final traveled = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..color = AppColors.gold;
      canvas.drawArc(rect, 0, -math.pi * nowT, false, traveled);
    }

    // A dot per time that falls within the arc.
    for (final p in prayers) {
      if (p.minutes < fajr || p.minutes > isha) continue;
      final pos = at(arcProgress(p.minutes, fajr, isha));
      final isNext = p.id == nextId;
      final passed = p.minutes <= nowMinutes;
      canvas.drawCircle(
        pos,
        isNext ? 6 : 4,
        Paint()..color = isNext ? AppColors.gold : (passed ? AppColors.sand : AppColors.mutedDark),
      );
      if (isNext) {
        canvas.drawCircle(
          pos,
          10,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = AppColors.gold.withValues(alpha: 0.5),
        );
      }
    }

    // Now dot with a soft glow.
    final nowPos = at(nowT);
    canvas.drawCircle(
      nowPos,
      12,
      Paint()
        ..color = AppColors.gold.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawCircle(nowPos, 7, Paint()..color = AppColors.sand);
    canvas.drawCircle(nowPos, 3.5, Paint()..color = AppColors.night);

    // End labels.
    _label(canvas, 'الفجر', at(0) + const Offset(0, 13), alignEnd: true, size: size);
    _label(canvas, 'العشاء', at(1) + const Offset(0, 13), alignEnd: false, size: size);
  }

  void _label(Canvas canvas, String text, Offset anchor, {required bool alignEnd, required Size size}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: readex(11, FontWeight.w400, color: AppColors.mutedDark)),
      textDirection: textDirection,
    )..layout();
    var dx = anchor.dx - tp.width / 2;
    dx = dx.clamp(0, size.width - tp.width);
    final dy = math.min(anchor.dy, size.height - tp.height);
    tp.paint(canvas, Offset(dx, dy));
  }

  @override
  bool shouldRepaint(DayArcPainter old) =>
      old.nowMinutes != nowMinutes || old.nextId != nextId || old.prayers != prayers;
}
