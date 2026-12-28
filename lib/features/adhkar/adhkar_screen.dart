import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../settings/app_settings.dart';
import 'adhkar_content.dart';
import 'counters.dart';

const _eastern = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
String arabicDigits(int n) => n.toString().split('').map((c) => _eastern[int.parse(c)]).join();

class AdhkarScreen extends ConsumerStatefulWidget {
  const AdhkarScreen({super.key});

  @override
  ConsumerState<AdhkarScreen> createState() => _AdhkarScreenState();
}

class _AdhkarScreenState extends ConsumerState<AdhkarScreen> {
  int _category = 0;
  int _page = 0;
  bool _list = false;
  final _pager = PageController();
  Timer? _advance;

  @override
  void initState() {
    super.initState();
    // Yesterday's counts go away when the tab opens on a new day.
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(countersProvider.notifier).refreshDay());
  }

  @override
  void dispose() {
    _advance?.cancel();
    _pager.dispose();
    super.dispose();
  }

  bool get _reduceMotion => MediaQuery.of(context).disableAnimations;

  void _goTo(int page) {
    _advance?.cancel();
    if (!_pager.hasClients) {
      setState(() => _page = page);
      return;
    }
    if (_reduceMotion) {
      _pager.jumpToPage(page);
    } else {
      _pager.animateToPage(page, duration: Motion.slow, curve: Curves.easeOutCubic);
    }
  }

  void _selectCategory(int i) {
    _advance?.cancel();
    setState(() {
      _category = i;
      _page = 0;
    });
    if (_pager.hasClients) _pager.jumpToPage(0);
  }

  void _count(AdhkarCategory category, Dhikr d) {
    final haptics = ref.read(settingsProvider).haptics;
    final counters = ref.read(countersProvider.notifier);
    final before = ref.read(countersProvider).of(d.id);
    if (before >= d.repeat) return;
    final now = counters.increment(d.id, d.repeat);
    final done = now >= d.repeat;
    if (haptics) unawaited(done ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact());
    if (done && _page < category.items.length - 1) {
      // Move on once the "done" tick has been seen.
      _advance?.cancel();
      _advance = Timer(const Duration(milliseconds: 450), () {
        if (mounted) _goTo(_page + 1);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(adhkarContentProvider);
    return content.when(
      loading: () => const SheetScaffold(
        header: TabHeader(title: 'الأذكار'),
        sheet: Center(child: CircularProgressIndicator(color: AppColors.ink)),
      ),
      error: (e, _) => SheetScaffold(
        header: const TabHeader(title: 'الأذكار'),
        sheet: Center(child: Text('تعذّر تحميل الأذكار', style: AppText.body())),
      ),
      data: _build,
    );
  }

  Widget _build(AdhkarContent content) {
    final categories = content.categories;
    final category = categories[_category.clamp(0, categories.length - 1)];
    final counters = ref.watch(countersProvider);
    final doneCount = category.items.where((d) => counters.of(d.id) >= d.repeat).length;
    final allDone = doneCount == category.items.length;

    return SheetScaffold(
      header: TabHeader(
        title: 'الأذكار',
        subtitle: '${category.title} · ${arabicDigits(doneCount)} من ${arabicDigits(category.items.length)}',
        trailing: IconButton(
          tooltip: _list ? 'عرض الذكر' : 'عرض القائمة',
          onPressed: () => setState(() => _list = !_list),
          icon: Icon(_list ? Icons.menu_book_rounded : Icons.format_list_bulleted_rounded, color: AppColors.sand),
        ),
      ),
      sheet: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _CategoryChips(categories: categories, selected: _category, onSelect: _selectCategory),
          if (allDone)
            _CategoryDone(
              title: category.title,
              onReset: () {
                ref.read(countersProvider.notifier).resetAll(category.items.map((d) => d.id));
                _goTo(0);
              },
            ),
          Expanded(
            child: _list
                ? _DhikrList(
                    category: category,
                    counters: counters,
                    reviewed: content.reviewed,
                    onOpen: (i) {
                      setState(() {
                        _list = false;
                        _page = i;
                      });
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (_pager.hasClients) _pager.jumpToPage(i);
                      });
                    },
                  )
                : PageView.builder(
                    key: PageStorageKey('adhkar_${category.id}'),
                    controller: _pager,
                    itemCount: category.items.length,
                    onPageChanged: (i) => setState(() => _page = i),
                    itemBuilder: (_, i) => _DhikrPage(dhikr: category.items[i], count: counters.of(category.items[i].id)),
                  ),
          ),
          if (!_list)
            _CounterBar(
              dhikr: category.items[_page.clamp(0, category.items.length - 1)],
              count: counters.of(category.items[_page.clamp(0, category.items.length - 1)].id),
              index: _page,
              total: category.items.length,
              onCount: () => _count(category, category.items[_page.clamp(0, category.items.length - 1)]),
              onReset: () => ref.read(countersProvider.notifier).reset(category.items[_page].id),
              onPrevious: _page > 0 ? () => _goTo(_page - 1) : null,
              onNext: _page < category.items.length - 1 ? () => _goTo(_page + 1) : null,
            ),
        ],
      ),
    );
  }
}

class _CategoryChips extends StatelessWidget {
  const _CategoryChips({required this.categories, required this.selected, required this.onSelect});

  final List<AdhkarCategory> categories;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 64,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.md, Space.lg, Space.sm),
        itemCount: categories.length,
        separatorBuilder: (_, _) => const SizedBox(width: Space.sm),
        itemBuilder: (_, i) {
          final on = i == selected;
          return ChoiceChip(
            label: Text(categories[i].title),
            selected: on,
            showCheckmark: false,
            selectedColor: AppColors.ink,
            backgroundColor: AppColors.card,
            side: BorderSide(color: on ? AppColors.ink : AppColors.borderLight),
            labelStyle: readex(14, on ? FontWeight.w600 : FontWeight.w500, color: on ? AppColors.sand : AppColors.ink),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Radii.chip)),
            onSelected: (_) => onSelect(i),
          );
        },
      ),
    );
  }
}

class _DhikrPage extends ConsumerWidget {
  const _DhikrPage({required this.dhikr, required this.count});

  final Dhikr dhikr;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale = ref.watch(settingsProvider.select((s) => s.textScale));
    final done = count >= dhikr.repeat;
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.sm, Space.lg, Space.lg),
      child: AnimatedContainer(
        duration: Motion.normal,
        padding: const EdgeInsetsDirectional.all(Space.xl),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(Radii.row),
          border: Border.all(color: done ? AppColors.gold : AppColors.borderLight, width: done ? 2 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(dhikr.label, style: AppText.caption())),
                if (dhikr.repeat > 1)
                  Text('يُكرَّر ${arabicDigits(dhikr.repeat)} مرات', style: AppText.caption()),
                if (done) ...[
                  const SizedBox(width: Space.sm),
                  const Icon(Icons.check_circle_rounded, color: Color(0xFF8A6420), size: 20, semanticLabel: 'تمّ'),
                ],
              ],
            ),
            const SizedBox(height: Space.lg),
            Text(
              dhikr.text,
              style: TextStyle(
                fontFamily: adhkarFont,
                fontSize: 22 * scale,
                height: 1.9,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: Space.lg),
            Text(dhikr.source, style: AppText.caption()),
          ],
        ),
      ),
    );
  }
}

class _CounterBar extends StatelessWidget {
  const _CounterBar({
    required this.dhikr,
    required this.count,
    required this.index,
    required this.total,
    required this.onCount,
    required this.onReset,
    required this.onPrevious,
    required this.onNext,
  });

  final Dhikr dhikr;
  final int count;
  final int index;
  final int total;
  final VoidCallback onCount;
  final VoidCallback onReset;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.sm, Space.lg, Space.lg),
      decoration: const BoxDecoration(
        color: AppColors.sand,
        border: Border(top: BorderSide(color: AppColors.borderLight)),
      ),
      child: Row(
        children: [
          // chevron icons mirror in RTL: "previous" points right, at the start.
          _NavButton(icon: Icons.chevron_left_rounded, tooltip: 'الذكر السابق', onPressed: onPrevious),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RingCounter(count: count, repeat: dhikr.repeat, onTap: onCount),
                const SizedBox(height: Space.xs),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('${arabicDigits(index + 1)} / ${arabicDigits(total)}', style: AppText.caption()),
                    if (count > 0)
                      TextButton(
                        onPressed: onReset,
                        style: TextButton.styleFrom(minimumSize: const Size(44, 32), padding: const EdgeInsets.symmetric(horizontal: Space.sm)),
                        child: Text('إعادة', style: readex(12, FontWeight.w600)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          _NavButton(icon: Icons.chevron_right_rounded, tooltip: 'الذكر التالي', onPressed: onNext),
        ],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      tooltip: tooltip,
      onPressed: onPressed,
      iconSize: 28,
      style: IconButton.styleFrom(
        minimumSize: const Size(52, 52),
        side: const BorderSide(color: AppColors.borderLight),
        foregroundColor: AppColors.ink,
      ),
      icon: Icon(icon),
    );
  }
}

/// Tap to count. The gold ring fills as the count nears the repeat.
class RingCounter extends StatelessWidget {
  const RingCounter({super.key, required this.count, required this.repeat, required this.onTap, this.size = 112});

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
          ? 'تمّ، ${arabicDigits(repeat)} من ${arabicDigits(repeat)}'
          : 'عدّاد، ${arabicDigits(count)} من ${arabicDigits(repeat)}، انقر للعدّ',
      excludeSemantics: true,
      child: Material(
        color: done ? AppColors.gold : AppColors.card,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: CustomPaint(
              painter: _RingPainter(progress: repeat == 0 ? 0 : count / repeat),
              child: Center(
                child: done
                    ? const Icon(Icons.check_rounded, size: 44, color: AppColors.ink)
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            arabicDigits(count),
                            style: readex(34, FontWeight.w500, color: AppColors.ink)
                                .copyWith(fontFeatures: const [FontFeature.tabularFigures()], height: 1.1),
                          ),
                          Text('من ${arabicDigits(repeat)}', style: AppText.caption()),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = 6.0;
    final rect = Offset.zero & size;
    final arcRect = rect.deflate(stroke / 2 + 2);
    canvas.drawArc(
      arcRect,
      0,
      math.pi * 2,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = AppColors.borderLight,
    );
    if (progress > 0) {
      canvas.drawArc(
        arcRect,
        -math.pi / 2,
        // Counter-clockwise, the reading direction for RTL.
        -math.pi * 2 * progress.clamp(0.0, 1.0),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..color = progress >= 1 ? AppColors.ink : AppColors.gold,
      );
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.progress != progress;
}

class _CategoryDone extends StatelessWidget {
  const _CategoryDone({required this.title, required this.onReset});

  final String title;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsetsDirectional.fromSTEB(Space.lg, 0, Space.lg, Space.sm),
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.sm, Space.sm, Space.sm),
      decoration: BoxDecoration(
        color: AppColors.gold.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(Radii.row),
        border: Border.all(color: AppColors.gold),
      ),
      child: Row(
        children: [
          const Icon(Icons.task_alt_rounded, color: AppColors.ink),
          const SizedBox(width: Space.md),
          Expanded(child: Text('أتممت $title', style: readex(14, FontWeight.w600, color: AppColors.ink))),
          TextButton(onPressed: onReset, child: const Text('البدء من جديد')),
        ],
      ),
    );
  }
}

class _DhikrList extends StatelessWidget {
  const _DhikrList({required this.category, required this.counters, required this.reviewed, required this.onOpen});

  final AdhkarCategory category;
  final Counters counters;
  final bool reviewed;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.sm, Space.lg, Space.xl),
      itemCount: category.items.length + 1,
      itemBuilder: (_, i) {
        if (i == category.items.length) {
          return Padding(
            padding: const EdgeInsetsDirectional.only(top: Space.md),
            child: Text(
              reviewed ? 'النصوص من حصن المسلم.' : 'النصوص منقولة من حصن المسلم وتنتظر مراجعة مختص قبل النشر.',
              style: AppText.caption(),
              textAlign: TextAlign.center,
            ),
          );
        }
        final d = category.items[i];
        final count = counters.of(d.id);
        final done = count >= d.repeat;
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: Space.sm),
          child: Material(
            color: AppColors.card,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Radii.row),
              side: BorderSide(color: done ? AppColors.gold : AppColors.borderLight),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(Radii.row),
              onTap: () => onOpen(i),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(Space.lg),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        d.text,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontFamily: adhkarFont, fontSize: 18, height: 1.7, color: AppColors.ink),
                      ),
                    ),
                    const SizedBox(width: Space.md),
                    done
                        ? const Icon(Icons.check_circle_rounded, color: Color(0xFF8A6420), semanticLabel: 'تمّ')
                        : Text('${arabicDigits(count)} من ${arabicDigits(d.repeat)}', style: AppText.caption()),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
