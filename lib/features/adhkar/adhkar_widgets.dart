import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import 'adhkar_content.dart';
import 'counters.dart';

/// "ذكر واحد", "ذكران", "3 أذكار", "11 ذكرًا".
String adhkarCount(int n) {
  if (n == 1) return 'ذكر واحد';
  if (n == 2) return 'ذكران';
  if (n >= 3 && n <= 10) return '$n أذكار';
  return '$n ذكرًا';
}

/// "مرة", "مرتان", "3 مرات", "33 مرة".
String timesLabel(int n) {
  if (n == 1) return 'مرة';
  if (n == 2) return 'مرتان';
  if (n >= 3 && n <= 10) return '$n مرات';
  return '$n مرة';
}

int doneIn(AdhkarCategory c, Counters counters) =>
    c.countable.where((d) => counters.of(d.id) >= d.repeat).length;

bool isDone(AdhkarCategory c, Counters counters) {
  final total = c.countable.length;
  return total > 0 && doneIn(c, counters) == total;
}

/// Search that ignores diacritics and common letter variants.
String normalizeArabic(String s) => s
    .replaceAll(RegExp('[ً-ٰٟـ]'), '')
    .replaceAll(RegExp('[إأآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه')
    .toLowerCase();

/// Tap to count. The gold ring fills as the count nears the repeat.
class RingCounter extends StatelessWidget {
  const RingCounter({super.key, required this.count, required this.repeat, required this.onTap, this.size = 120});

  final int count;
  final int repeat;
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final done = count >= repeat;
    return Semantics(
      button: true,
      label: done
          ? 'تمّ، $repeat من $repeat'
          : 'عدّاد، $count من $repeat، انقر للعدّ',
      excludeSemantics: true,
      child: AnimatedScale(
        scale: done ? 1.04 : 1,
        duration: Motion.normal,
        curve: Curves.easeOutBack,
        child: Material(
          color: done ? AppColors.gold : AppColors.card,
          shape: const CircleBorder(),
          elevation: done ? 0 : 1,
          shadowColor: AppColors.ink.withValues(alpha: 0.2),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: size,
              child: CustomPaint(
                painter: RingPainter(progress: repeat == 0 ? 0 : count / repeat),
                child: Center(
                  child: AnimatedSwitcher(
                    duration: Motion.fast,
                    child: done
                        ? const Icon(Icons.check_rounded, key: ValueKey('done'), size: 48, color: AppColors.ink)
                        : Column(
                            key: ValueKey(count),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$count',
                                style: readex(36, FontWeight.w500, color: AppColors.ink)
                                    .copyWith(fontFeatures: const [FontFeature.tabularFigures()], height: 1.1),
                              ),
                              Text('من $repeat', style: AppText.caption()),
                            ],
                          ),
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

class RingPainter extends CustomPainter {
  RingPainter({required this.progress, this.stroke = 6, this.track = AppColors.borderLight});

  final double progress;
  final double stroke;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final arc = (Offset.zero & size).deflate(stroke / 2 + 2);
    canvas.drawArc(
      arc,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = track,
    );
    if (progress <= 0) return;
    canvas.drawArc(
      arc,
      -math.pi / 2,
      // Counter-clockwise: the reading direction in RTL.
      -math.pi * 2 * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..color = progress >= 1 ? AppColors.ink : AppColors.gold,
    );
  }

  @override
  bool shouldRepaint(RingPainter old) => old.progress != progress || old.track != track;
}

/// Small progress ring for lists and cards.
class MiniRing extends StatelessWidget {
  const MiniRing({super.key, required this.done, required this.total, this.size = 40, this.onDark = false});

  final int done;
  final int total;
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    final complete = total > 0 && done >= total;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: RingPainter(
          progress: total == 0 ? 0 : done / total,
          stroke: 3.5,
          track: onDark ? AppColors.borderDark : AppColors.borderLight,
        ),
        child: Center(
          child: complete
              ? Icon(Icons.check_rounded, size: size * 0.5, color: onDark ? AppColors.gold : AppColors.ink)
              : Text(
                  '$done',
                  style: readex(size * 0.32, FontWeight.w600, color: onDark ? AppColors.sand : AppColors.ink),
                ),
        ),
      ),
    );
  }
}
