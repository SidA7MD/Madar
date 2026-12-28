import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';
import '../times/prayers_controller.dart';
import '../today/clock.dart';
import 'adhkar_content.dart';
import 'adhkar_widgets.dart';
import 'counters.dart';

/// Browse every category: today's adhkar first, then all sections, with search.
class AdhkarHomeScreen extends ConsumerStatefulWidget {
  const AdhkarHomeScreen({super.key});

  @override
  ConsumerState<AdhkarHomeScreen> createState() => _AdhkarHomeScreenState();
}

class _AdhkarHomeScreenState extends ConsumerState<AdhkarHomeScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void initState() {
    super.initState();
    // Yesterday's counts go away when the tab opens on a new day.
    WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(countersProvider.notifier).refreshDay());
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(String id) => context.go('/adhkar/$id');

  @override
  Widget build(BuildContext context) {
    final content = ref.watch(adhkarContentProvider);
    return SheetScaffold(
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const TabHeader(title: 'الأذكار', subtitle: 'من حصن المسلم'),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, 0, Space.lg, Space.xl),
            child: _SearchField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
        ],
      ),
      sheet: content.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.ink)),
        error: (_, _) => Center(child: Text('تعذّر تحميل الأذكار', style: AppText.body())),
        data: (c) => _query.isEmpty ? _Browse(content: c, onOpen: _open) : _Results(content: c, query: _query, onOpen: _open),
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.controller, required this.onChanged});

  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      style: AppText.body(color: AppColors.sand),
      cursorColor: AppColors.gold,
      decoration: InputDecoration(
        hintText: 'ابحث عن ذكر أو مناسبة',
        hintStyle: readex(15, FontWeight.w400, color: AppColors.mutedDark),
        filled: true,
        fillColor: AppColors.borderDark.withValues(alpha: 0.6),
        prefixIcon: const Icon(Icons.search_rounded, color: AppColors.mutedDark),
        suffixIcon: controller.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'مسح البحث',
                icon: const Icon(Icons.close_rounded, color: AppColors.mutedDark),
                onPressed: () {
                  controller.clear();
                  onChanged('');
                },
              ),
        contentPadding: const EdgeInsetsDirectional.symmetric(vertical: Space.md),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.chip), borderSide: BorderSide.none),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(Radii.chip), borderSide: BorderSide.none),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(Radii.chip),
          borderSide: const BorderSide(color: AppColors.gold),
        ),
      ),
    );
  }
}

class _Browse extends ConsumerWidget {
  const _Browse({required this.content, required this.onOpen});

  final AdhkarContent content;
  final ValueChanged<String> onOpen;

  static const _quick = [
    ('c28', 'النوم', Icons.bedtime_outlined),
    ('c1', 'الاستيقاظ', Icons.wb_twilight_rounded),
    ('c25', 'بعد الصلاة', Icons.mosque_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counters = ref.watch(countersProvider);
    final timely = timelyCategory(ref.watch(prayersProvider), ref.watch(minuteProvider));
    final sections = content.sections.where((s) => s.title != 'أذكار اليوم').toList();
    final morning = content.category(morningId);
    final evening = content.category(eveningId);

    final top = <Widget>[
        if (morning != null && evening != null)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _TimeCard(
                    category: morning,
                    counters: counters,
                    icon: Icons.wb_sunny_rounded,
                    now: timely == morningId,
                    onTap: () => onOpen(morningId),
                  ),
                ),
                const SizedBox(width: Space.md),
                Expanded(
                  child: _TimeCard(
                    category: evening,
                    counters: counters,
                    icon: Icons.nights_stay_rounded,
                    now: timely == eveningId,
                    onTap: () => onOpen(eveningId),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: Space.md),
        Row(
          children: [
            for (final (id, label, icon) in _quick)
              if (content.category(id) case final c?)
                Expanded(
                  child: Padding(
                    padding: EdgeInsetsDirectional.only(end: id == _quick.last.$1 ? 0 : Space.sm),
                    child: _QuickTile(
                      label: label,
                      icon: icon,
                      done: isDone(c, counters),
                      onTap: () => onOpen(id),
                    ),
                  ),
                ),
          ],
        ),
    ];
    // Rows are built one by one as they scroll in, so a long section never
    // builds in a single frame.
    final rows = <Widget Function()>[
      for (final s in sections) ...[
        () => _SectionHeader(title: s.title),
        for (var i = 0; i < s.categories.length; i++)
          () => _GroupedRow(
                first: i == 0,
                last: i == s.categories.length - 1,
                child: _CategoryRow(
                  category: s.categories[i],
                  counters: counters,
                  onTap: () => onOpen(s.categories[i].id),
                ),
              ),
      ],
      () => const SizedBox(height: Space.xl),
      () => Text(
          content.reviewed
              ? 'النصوص من «حصن المسلم» لسعيد بن علي بن وهف القحطاني.'
              : 'النصوص من «حصن المسلم» لسعيد بن علي بن وهف القحطاني، وتنتظر مراجعة مختص قبل النشر.',
          style: AppText.caption(),
          textAlign: TextAlign.center,
        ),
    ];
    return ListView.builder(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.xl, Space.lg, Space.xxl),
      itemCount: top.length + rows.length,
      itemBuilder: (_, i) => i < top.length ? top[i] : rows[i - top.length](),
    );
  }
}

/// Morning or evening card; the one for the current time is highlighted.
class _TimeCard extends StatelessWidget {
  const _TimeCard({
    required this.category,
    required this.counters,
    required this.icon,
    required this.now,
    required this.onTap,
  });

  final AdhkarCategory category;
  final Counters counters;
  final IconData icon;
  final bool now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = doneIn(category, counters);
    final total = category.countable.length;
    final fg = now ? AppColors.sand : AppColors.ink;
    return Semantics(
      button: true,
      label: '${category.title}، $done من $total${now ? '، وقتها الآن' : ''}',
      excludeSemantics: true,
      child: Material(
        color: now ? AppColors.night : AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.row),
          side: BorderSide(color: now ? AppColors.gold : AppColors.borderLight, width: now ? 1.5 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.all(Space.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: AppColors.gold, size: 28),
                    const Spacer(),
                    if (now)
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Container(
                        padding: const EdgeInsetsDirectional.symmetric(horizontal: Space.sm, vertical: 2),
                        decoration: BoxDecoration(color: AppColors.gold, borderRadius: BorderRadius.circular(8)),
                        child: Text('الآن', style: readex(11, FontWeight.w600, color: AppColors.ink)),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: Space.lg),
                Text(category.title, style: readex(17, FontWeight.w600, color: fg)),
                const SizedBox(height: Space.md),
                Text(
                  '$done من $total',
                  style: readex(12, FontWeight.w500, color: now ? AppColors.mutedDark : AppColors.mutedLight),
                ),
                const SizedBox(height: Space.xs),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: total == 0 ? 0 : done / total,
                    minHeight: 5,
                    color: AppColors.gold,
                    backgroundColor: now ? AppColors.borderDark : AppColors.borderLight,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({required this.label, required this.icon, required this.done, required this.onTap});

  final String label;
  final IconData icon;
  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Radii.row),
        side: BorderSide(color: done ? AppColors.gold : AppColors.borderLight),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.row),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(vertical: Space.md, horizontal: Space.sm),
          child: Column(
            children: [
              Icon(done ? Icons.check_circle_rounded : icon, color: done ? const Color(0xFF8A6420) : AppColors.ink),
              const SizedBox(height: Space.xs),
              Text(label, style: readex(13, FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.xs, Space.xl, Space.xs, Space.sm),
      child: Semantics(header: true, child: Text(title, style: readex(15, FontWeight.w600, color: AppColors.ink))),
    );
  }
}

class _GroupedRow extends StatelessWidget {
  const _GroupedRow({required this.first, required this.last, required this.child});

  final bool first;
  final bool last;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(Radii.row);
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: first ? r : Radius.zero, bottom: last ? r : Radius.zero),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!first) const Divider(height: 1, indent: Space.lg, endIndent: Space.lg, color: AppColors.borderLight),
          child,
        ],
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({required this.category, required this.counters, required this.onTap, this.match});

  final AdhkarCategory category;
  final Counters counters;
  final VoidCallback onTap;

  /// For search results: the matching text.
  final String? match;

  @override
  Widget build(BuildContext context) {
    final done = isDone(category, counters);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.md, Space.md, Space.md),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(category.title, style: readex(15, FontWeight.w500)),
                    if (match != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(top: 2),
                        child: Text(
                          match!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontFamily: adhkarFont, fontSize: 14, color: AppColors.mutedLight),
                        ),
                      ),
                  ],
                ),
              ),
              if (done)
                const Padding(
                  padding: EdgeInsetsDirectional.only(end: Space.sm),
                  child: Icon(Icons.check_circle_rounded, size: 18, color: Color(0xFF8A6420), semanticLabel: 'تمّ اليوم'),
                )
              else
                Text(adhkarCount(category.items.length), style: AppText.caption()),
              // chevron_right mirrors in RTL and points left: "open".
              const Icon(Icons.chevron_right_rounded, color: AppColors.mutedLight),
            ],
          ),
        ),
      ),
    );
  }
}

class _Results extends ConsumerWidget {
  const _Results({required this.content, required this.query, required this.onOpen});

  final AdhkarContent content;
  final String query;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final counters = ref.watch(countersProvider);
    final q = normalizeArabic(query);
    final results = <(AdhkarCategory, String?)>[];
    for (final c in content.categories) {
      if (normalizeArabic(c.title).contains(q)) {
        results.add((c, null));
        continue;
      }
      final hit = c.items.where((d) => normalizeArabic('${d.title} ${d.text}').contains(q)).firstOrNull;
      if (hit != null) results.add((c, hit.title.isNotEmpty ? hit.title : hit.text));
    }
    if (results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(Space.xxl),
          child: Text('لا نتائج لـ«$query»', style: AppText.body(color: AppColors.mutedLight)),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsetsDirectional.fromSTEB(Space.lg, Space.xl, Space.lg, Space.xl),
      itemCount: results.length,
      separatorBuilder: (_, _) => const SizedBox(height: Space.sm),
      itemBuilder: (_, i) => Material(
        color: AppColors.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Radii.row),
          side: const BorderSide(color: AppColors.borderLight),
        ),
        clipBehavior: Clip.antiAlias,
        child: _CategoryRow(
          category: results[i].$1,
          counters: counters,
          match: results[i].$2,
          onTap: () => onOpen(results[i].$1.id),
        ),
      ),
    );
  }
}
