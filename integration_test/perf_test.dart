import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:madar/features/adhkar/adhkar_widgets.dart';
import 'package:madar/main.dart' as app;

/// Scrolls, swipes and counts on a real phone in profile mode and reports
/// frame build and raster times ("no dropped frames" in the build doc).
void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('scrolling, swiping and counting stay within the frame budget', (t) async {
    unawaited(app.main());
    await t.pumpAndSettle(const Duration(seconds: 2));

    await binding.watchPerformance(() async {
      // Today.
      final today = find.byType(CustomScrollView).first;
      for (var i = 0; i < 2; i++) {
        await t.fling(today, const Offset(0, -500), 2500);
        await t.pumpAndSettle();
        await t.fling(today, const Offset(0, 500), 2500);
        await t.pumpAndSettle();
      }

      // Adhkar browser.
      await t.tap(find.text('الأذكار').last);
      await t.pumpAndSettle();
      final list = find.byType(ListView).first;
      for (var i = 0; i < 4; i++) {
        await t.fling(list, const Offset(0, -900), 3000);
        await t.pumpAndSettle();
      }
      for (var i = 0; i < 4; i++) {
        await t.fling(list, const Offset(0, 900), 3000);
        await t.pumpAndSettle();
      }

      // Reader: swipe pages and count.
      await t.tap(find.text('أذكار الصباح'));
      await t.pumpAndSettle();
      final pages = find.byType(PageView);
      for (var i = 0; i < 6; i++) {
        await t.fling(pages, const Offset(500, 0), 2000);
        await t.pumpAndSettle();
      }
      for (var i = 0; i < 12; i++) {
        await t.tap(find.byType(RingCounter));
        await t.pump(const Duration(milliseconds: 120));
      }
      await t.pumpAndSettle();
    }, reportKey: 'interaction');
  });
}
