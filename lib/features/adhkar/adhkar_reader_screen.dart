import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../settings/app_settings.dart';
import 'adhkar_content.dart';
import 'adhkar_widgets.dart';
import 'counters.dart';

/// Reads one category: one dhikr per page, a ring counter, swipe or arrows.
class AdhkarReaderScreen extends ConsumerStatefulWidget {
  const AdhkarReaderScreen({super.key, required this.categoryId});

  final String categoryId;

  @override
  ConsumerState<AdhkarReaderScreen> createState() => _AdhkarReaderScreenState();
}

class _AdhkarReaderScreenState extends ConsumerState<AdhkarReaderScreen> {
  final _pager = PageController();
  int _page = 0;
  bool _list = false;
  Timer? _advance;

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

  void _back() => context.canPop() ? context.pop() : context.go('/adhkar');

  void _count(AdhkarCategory category, Dhikr d) {
    final counters = ref.read(countersProvider.notifier);
    if (ref.read(countersProvider).of(d.id) >= d.repeat) return;
    final now = counters.increment(d.id, d.repeat);
    final done = now >= d.repeat;
    if (ref.read(settingsProvider).haptics) {
      unawaited(done ? HapticFeedback.heavyImpact() : HapticFeedback.lightImpact());
    }
    if (!done) return;
    if (isDone(category, ref.read(countersProvider))) {
      _advance = Timer(const Duration(milliseconds: 500), () {
        if (mounted) _showComplete(category);
      });
    } else if (_page < category.items.length - 1) {
      // Move on once the tick has been seen.
      _advance?.cancel();
      _advance = Timer(const Duration(milliseconds: 450), () {
        if (mounted) _goTo(_page + 1);
      });
    }
  }

  void _showComplete(AdhkarCategory category) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => _CompleteSheet(
        title: category.title,
        onBack: () {
          Navigator.pop(sheet);
          _back();
        },
        onRestart: () {
          Navigator.pop(sheet);
          ref.read(countersProvider.notifier).resetAll(category.items.map((d) => d.id));
          _goTo(0);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(adhkarContentProvider);
    final category = content.value?.category(widget.categoryId);
    if (category == null) {
      return Scaffold(
        backgroundColor: AppColors.night,
        body: Center(
          child: content.isLoading
              ? const CircularProgressIndicator(color: AppColors.gold)
              : Text('لم يُعثر على هذه الأذكار', style: AppText.body(color: AppColors.sand)),
        ),
      );
    }
    final counters = ref.watch(countersProvider);
    final page = _page.clamp(0, category.items.length - 1);
    final current = category.items[page];
    final done = doneIn(category, counters);
    final total = category.countable.length;

    return Scaffold(
      backgroundColor: AppColors.night,
      body: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ReaderHeader(
              title: category.title,
              done: done,
              total: total,
              list: _list,
              onBack: _back,
              onToggleList: () => setState(() => _list = !_list),
            ),
            Expanded(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  color: AppColors.sand,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
                  child: _list
                      ? _DhikrList(
                          category: category,
                          counters: counters,
                          current: page,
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
                      : Column(
                          children: [
                            Expanded(
                              child: PageView.builder(
                                controller: _pager,
                                // Lay out the neighbouring pages while idle, not mid-swipe.
                                allowImplicitScrolling: true,
                                itemCount: category.items.length,
                                onPageChanged: (i) {
                                  _advance?.cancel();
                                  setState(() => _page = i);
                                },
                                itemBuilder: (_, i) => _DhikrPage(
                                  dhikr: category.items[i],
                                  count: counters.of(category.items[i].id),
                                ),
                              ),
                            ),
                            _CounterBar(
                              dhikr: current,
                              count: counters.of(current.id),
                              index: page,
                              total: category.items.length,
                              onCount: () => _count(category, current),
                              onReset: () => ref.read(countersProvider.notifier).reset(current.id),
                              onPrevious: page > 0 ? () => _goTo(page - 1) : null,
                              onNext: page < category.items.length - 1 ? () => _goTo(page + 1) : null,
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReaderHeader extends StatelessWidget {
  const _ReaderHeader({
    required this.title,
    required this.done,
    required this.total,
    required this.list,
    required this.onBack,
    required this.onToggleList,
  });

  final String title;
  final int done;
  final int total;
  final bool list;
  final VoidCallback onBack;
  final VoidCallback onToggleList;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.xs, Space.sm, Space.xs, Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'رجوع',
                onPressed: onBack,
                // arrow_back is mirrored in RTL, so it points right.
                icon: const Icon(Icons.arrow_back_rounded, color: AppColors.sand),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: AppText.title(color: AppColors.sand), maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ),
              IconButton(
                tooltip: list ? 'عرض الذكر' : 'عرض القائمة',
                onPressed: onToggleList,
                icon: Icon(list ? Icons.auto_stories_rounded : Icons.format_list_bulleted_rounded, color: AppColors.sand),
              ),
            ],
          ),
          if (total > 0)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.sm, Space.lg, 0),
              child: Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(end: done / total),
                        duration: Motion.normal,
                        builder: (_, v, _) => LinearProgressIndicator(
                          value: v,
                          minHeight: 5,
                          color: AppColors.gold,
                          backgroundColor: AppColors.borderDark,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: Space.md),
                  Text(
                    '$done من $total',
                    style: AppText.caption(color: AppColors.mutedDark),
                  ),
                ],
              ),
            ),
        ],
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
    final done = !dhikr.isGuidance && count >= dhikr.repeat;
    final short = dhikr.text.length < 140;

    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.xl, Space.lg, Space.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (dhikr.isGuidance)
                const _Pill(text: 'إرشاد', icon: Icons.lightbulb_outline_rounded)
              else if (dhikr.title.isNotEmpty)
                Flexible(child: _Pill(text: dhikr.title)),
              const Spacer(),
              if (!dhikr.isGuidance && dhikr.repeat > 1) _Pill(text: timesLabel(dhikr.repeat), quiet: true),
              if (done) ...[
                const SizedBox(width: Space.sm),
                const Icon(Icons.check_circle_rounded, color: Color(0xFF8A6420), size: 22, semanticLabel: 'تمّ'),
              ],
            ],
          ),
          const SizedBox(height: Space.xl),
          AnimatedOpacity(
            opacity: done ? 0.55 : 1,
            duration: Motion.normal,
            child: dhikr.isGuidance
                ? Text(
                    dhikr.text,
                    style: readex(17 * scale.clamp(1.0, 1.3), FontWeight.w400, color: AppColors.ink, height: 1.9),
                  )
                : Text(
                    dhikr.text,
                    textAlign: short ? TextAlign.center : TextAlign.justify,
                    style: TextStyle(
                      fontFamily: adhkarFont,
                      fontSize: 24 * scale,
                      height: 2.0,
                      color: AppColors.ink,
                    ),
                  ),
          ),
          if (dhikr.note.isNotEmpty) ...[
            const SizedBox(height: Space.xl),
            _InfoBox(icon: Icons.info_outline_rounded, label: 'تنبيه', text: dhikr.note),
          ],
          if (dhikr.virtue.isNotEmpty) ...[
            const SizedBox(height: Space.md),
            _InfoBox(icon: Icons.star_outline_rounded, label: 'فضله', text: dhikr.virtue, gold: true),
          ],
          const SizedBox(height: Space.lg),
          Text(dhikr.source, style: AppText.caption(), textAlign: TextAlign.end),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.icon, this.quiet = false});

  final String text;
  final IconData? icon;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: Space.md, vertical: Space.xs + 2),
      decoration: BoxDecoration(
        color: quiet ? Colors.transparent : AppColors.gold.withValues(alpha: 0.22),
        borderRadius: BorderRadius.circular(Radii.chip),
        border: quiet ? Border.all(color: AppColors.borderLight) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 16, color: AppColors.ink), const SizedBox(width: Space.xs)],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: readex(13, quiet ? FontWeight.w500 : FontWeight.w600, color: quiet ? AppColors.mutedLight : AppColors.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoBox extends StatelessWidget {
  const _InfoBox({required this.icon, required this.label, required this.text, this.gold = false});

  final IconData icon;
  final String label;
  final String text;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.all(Space.lg),
      decoration: BoxDecoration(
        color: gold ? AppColors.gold.withValues(alpha: 0.14) : AppColors.card,
        borderRadius: BorderRadius.circular(Radii.chip),
        border: Border.all(color: gold ? AppColors.gold.withValues(alpha: 0.6) : AppColors.borderLight),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: gold ? const Color(0xFF8A6420) : AppColors.mutedLight),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '$label: ', style: readex(14, FontWeight.w600, color: AppColors.ink)),
                TextSpan(text: text, style: readex(14, FontWeight.w400, color: AppColors.ink, height: 1.7)),
              ]),
            ),
          ),
        ],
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
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.md, Space.lg, Space.lg),
      decoration: BoxDecoration(
        color: AppColors.sand,
        boxShadow: [BoxShadow(color: AppColors.ink.withValues(alpha: 0.06), blurRadius: 16, offset: const Offset(0, -4))],
      ),
      child: Row(
        children: [
          // chevron icons mirror in RTL: "previous" points right, at the start.
          _NavButton(icon: Icons.chevron_left_rounded, tooltip: 'الذكر السابق', onPressed: onPrevious),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (dhikr.isGuidance)
                  SizedBox(
                    height: 120,
                    child: Center(
                      child: FilledButton.icon(
                        onPressed: onNext,
                        icon: const Icon(Icons.chevron_right_rounded),
                        label: Text(onNext == null ? 'آخر الأذكار' : 'التالي'),
                      ),
                    ),
                  )
                else
                  RingCounter(count: count, repeat: dhikr.repeat, onTap: onCount),
                const SizedBox(height: Space.xs),
                SizedBox(
                  height: 32,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('${index + 1} من $total', style: AppText.caption()),
                      if (!dhikr.isGuidance && count > 0)
                        TextButton(
                          onPressed: onReset,
                          style: TextButton.styleFrom(
                            minimumSize: const Size(44, 32),
                            padding: const EdgeInsets.symmetric(horizontal: Space.sm),
                          ),
                          child: Text('إعادة', style: readex(12, FontWeight.w600)),
                        ),
                    ],
                  ),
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

class _DhikrList extends StatelessWidget {
  const _DhikrList({required this.category, required this.counters, required this.current, required this.onOpen});

  final AdhkarCategory category;
  final Counters counters;
  final int current;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.xl, Space.lg, Space.xl),
      itemCount: category.items.length,
      separatorBuilder: (_, _) => const SizedBox(height: Space.sm),
      itemBuilder: (_, i) {
        final d = category.items[i];
        final count = counters.of(d.id);
        final done = !d.isGuidance && count >= d.repeat;
        return Material(
          color: AppColors.card,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.row),
            side: BorderSide(color: i == current ? AppColors.ink : (done ? AppColors.gold : AppColors.borderLight)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.row),
            onTap: () => onOpen(i),
            child: Padding(
              padding: const EdgeInsetsDirectional.all(Space.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (d.title.isNotEmpty || d.isGuidance)
                          Text(d.isGuidance ? 'إرشاد' : d.title, style: readex(13, FontWeight.w600)),
                        Text(
                          d.text,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: d.isGuidance
                              ? readex(14, FontWeight.w400, color: AppColors.mutedLight, height: 1.6)
                              : const TextStyle(fontFamily: adhkarFont, fontSize: 18, height: 1.7, color: AppColors.ink),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: Space.md),
                  if (d.isGuidance)
                    const SizedBox.shrink()
                  else if (done)
                    const Icon(Icons.check_circle_rounded, color: Color(0xFF8A6420), semanticLabel: 'تمّ')
                  else
                    MiniRing(done: count, total: d.repeat, size: 36),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _CompleteSheet extends StatelessWidget {
  const _CompleteSheet({required this.title, required this.onBack, required this.onRestart});

  final String title;
  final VoidCallback onBack;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.xl, 0, Space.xl, Space.xl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(color: AppColors.gold, shape: BoxShape.circle),
            child: const Icon(Icons.task_alt_rounded, size: 40, color: AppColors.ink),
          ),
          const SizedBox(height: Space.lg),
          Text('تقبّل الله منك', style: AppText.title()),
          const SizedBox(height: Space.xs),
          Text('أتممت $title', style: AppText.body(color: AppColors.mutedLight), textAlign: TextAlign.center),
          const SizedBox(height: Space.xl),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: onBack, child: const Text('العودة إلى الأذكار')),
          ),
          const SizedBox(height: Space.sm),
          TextButton(onPressed: onRestart, child: const Text('البدء من جديد')),
        ],
      ),
    );
  }
}
