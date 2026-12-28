import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

@immutable
class Dhikr {
  const Dhikr({
    required this.id,
    required this.label,
    required this.text,
    required this.repeat,
    required this.source,
  });

  final String id;
  final String label;
  final String text;
  final int repeat;
  final String source;

  factory Dhikr.fromJson(Map<String, dynamic> j) => Dhikr(
        id: j['id'] as String,
        label: (j['label'] as String?) ?? '',
        text: j['text'] as String,
        repeat: j['repeat'] as int,
        source: j['source'] as String,
      );
}

@immutable
class AdhkarCategory {
  const AdhkarCategory({required this.id, required this.title, required this.items});

  final String id;
  final String title;
  final List<Dhikr> items;

  factory AdhkarCategory.fromJson(Map<String, dynamic> j) => AdhkarCategory(
        id: j['id'] as String,
        title: j['title'] as String,
        items: [
          for (final i in j['items'] as List<dynamic>) Dhikr.fromJson(i as Map<String, dynamic>),
        ],
      );
}

@immutable
class AdhkarContent {
  const AdhkarContent({required this.version, required this.source, required this.reviewed, required this.categories});

  final int version;
  final String source;

  /// False until a person with religious knowledge signs off the text.
  final bool reviewed;
  final List<AdhkarCategory> categories;

  factory AdhkarContent.fromJson(Map<String, dynamic> j) => AdhkarContent(
        version: j['version'] as int,
        source: (j['source'] as String?) ?? '',
        reviewed: (j['reviewed'] as bool?) ?? false,
        categories: [
          for (final c in j['categories'] as List<dynamic>) AdhkarCategory.fromJson(c as Map<String, dynamic>),
        ],
      );

  /// Problems that must block shipping the file. Empty means valid.
  List<String> validate() {
    final problems = <String>[];
    final ids = <String>{};
    if (categories.isEmpty) problems.add('no categories');
    for (final c in categories) {
      if (c.items.isEmpty) problems.add('${c.id}: empty category');
      for (final d in c.items) {
        if (!ids.add(d.id)) problems.add('${d.id}: duplicate id');
        if (d.text.trim().isEmpty) problems.add('${d.id}: empty text');
        if (d.repeat < 1) problems.add('${d.id}: repeat < 1');
        if (d.source.trim().isEmpty) problems.add('${d.id}: no source');
      }
    }
    return problems;
  }
}

const adhkarAsset = 'assets/adhkar/adhkar.json';

/// Loaded the first time the adhkar tab opens, never at startup.
final adhkarContentProvider = FutureProvider<AdhkarContent>((ref) async {
  final raw = await rootBundle.loadString(adhkarAsset);
  return AdhkarContent.fromJson(jsonDecode(raw) as Map<String, dynamic>);
});
