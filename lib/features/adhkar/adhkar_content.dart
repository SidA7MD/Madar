import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../times/prayer_time.dart';

enum DhikrKind {
  /// Words to say, with a counter.
  dhikr,

  /// An action or teaching ("يبدأ برجله اليمنى"), shown without a counter.
  guidance,
}

@immutable
class Dhikr {
  const Dhikr({
    required this.id,
    required this.text,
    required this.repeat,
    required this.source,
    this.kind = DhikrKind.dhikr,
    this.title = '',
    this.note = '',
    this.virtue = '',
  });

  final String id;
  final DhikrKind kind;

  /// Short name, e.g. "آية الكرسي". May be empty.
  final String title;

  /// Only the words to say (or, for guidance, the instruction).
  final String text;
  final int repeat;

  /// When or how to say it, kept apart from the words.
  final String note;

  /// Its stated reward, from the source.
  final String virtue;
  final String source;

  bool get isGuidance => kind == DhikrKind.guidance;

  factory Dhikr.fromJson(Map<String, dynamic> j) => Dhikr(
        id: j['id'] as String,
        kind: j['kind'] == 'guidance' ? DhikrKind.guidance : DhikrKind.dhikr,
        title: (j['title'] as String?) ?? '',
        text: j['text'] as String,
        repeat: (j['repeat'] as int?) ?? 1,
        note: (j['note'] as String?) ?? '',
        virtue: (j['virtue'] as String?) ?? '',
        source: j['source'] as String,
      );
}

@immutable
class AdhkarCategory {
  const AdhkarCategory({required this.id, required this.title, required this.items});

  final String id;
  final String title;
  final List<Dhikr> items;

  /// Items with a counter (guidance items do not count towards progress).
  Iterable<Dhikr> get countable => items.where((d) => !d.isGuidance);

  factory AdhkarCategory.fromJson(Map<String, dynamic> j) => AdhkarCategory(
        id: j['id'] as String,
        title: j['title'] as String,
        items: [for (final i in j['items'] as List<dynamic>) Dhikr.fromJson(i as Map<String, dynamic>)],
      );
}

@immutable
class AdhkarSection {
  const AdhkarSection({required this.title, required this.categories});

  final String title;
  final List<AdhkarCategory> categories;

  factory AdhkarSection.fromJson(Map<String, dynamic> j) => AdhkarSection(
        title: j['title'] as String,
        categories: [
          for (final c in j['categories'] as List<dynamic>) AdhkarCategory.fromJson(c as Map<String, dynamic>),
        ],
      );
}

@immutable
class AdhkarContent {
  AdhkarContent({required this.version, required this.source, required this.reviewed, required this.sections})
      : _byId = {for (final s in sections) for (final c in s.categories) c.id: c};

  final int version;
  final String source;

  /// False until a person with religious knowledge signs off the text.
  final bool reviewed;
  final List<AdhkarSection> sections;
  final Map<String, AdhkarCategory> _byId;

  Iterable<AdhkarCategory> get categories => sections.expand((s) => s.categories);

  AdhkarCategory? category(String id) => _byId[id];

  factory AdhkarContent.fromJson(Map<String, dynamic> j) => AdhkarContent(
        version: j['version'] as int,
        source: (j['source'] as String?) ?? '',
        reviewed: (j['reviewed'] as bool?) ?? false,
        sections: [for (final s in j['sections'] as List<dynamic>) AdhkarSection.fromJson(s as Map<String, dynamic>)],
      );

  /// Problems that must block shipping the file. Empty means valid.
  List<String> validate() {
    final problems = <String>[];
    final ids = <String>{};
    final categoryIds = <String>{};
    if (sections.isEmpty) problems.add('no sections');
    for (final c in categories) {
      if (!categoryIds.add(c.id)) problems.add('${c.id}: duplicate category');
      if (c.items.isEmpty) problems.add('${c.id}: empty category');
      for (final d in c.items) {
        if (!ids.add(d.id)) problems.add('${d.id}: duplicate id');
        if (d.text.trim().isEmpty) problems.add('${d.id}: empty text');
        if (d.repeat < 1) problems.add('${d.id}: repeat < 1');
        if (d.isGuidance && d.repeat != 1) problems.add('${d.id}: guidance with a count');
        if (d.source.trim().isEmpty) problems.add('${d.id}: no source');
        if (RegExp(r'\(\(|\)\)|\[|\]|\*').hasMatch(d.text)) problems.add('${d.id}: leftover brackets');
      }
    }
    return problems;
  }
}

const adhkarAsset = 'assets/adhkar/adhkar.json';
const morningId = 'morning';
const eveningId = 'evening';

/// Loaded the first time the adhkar tab opens, never at startup. Parsed on a
/// background isolate so opening the tab does not drop frames.
final adhkarContentProvider = FutureProvider<AdhkarContent>((ref) async {
  final raw = await rootBundle.loadString(adhkarAsset);
  return compute(parseAdhkar, raw);
});

AdhkarContent parseAdhkar(String raw) => AdhkarContent.fromJson(jsonDecode(raw) as Map<String, dynamic>);

/// Morning adhkar from الفجر until العصر, evening from العصر until the next الفجر.
String timelyCategory(List<PrayerTime> prayers, DateTime now) {
  int at(int id, int fallback) => prayers.where((p) => p.id == id).firstOrNull?.minutes ?? fallback;
  final fajr = at(PrayerTime.fajrId, 5 * 60);
  final asr = at(PrayerTime.asrId, 15 * 60 + 30);
  final m = now.hour * 60 + now.minute;
  return m >= fajr && m < asr ? morningId : eveningId;
}
