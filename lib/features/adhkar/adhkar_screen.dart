import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/widgets.dart';

/// Placeholder until Phase 5 (reader, ring counter, categories).
class AdhkarScreen extends StatelessWidget {
  const AdhkarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SheetScaffold(
      header: const TabHeader(title: 'الأذكار', subtitle: 'الصباح والمساء وما بعدهما'),
      sheet: Center(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(Space.xxl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.menu_book_rounded, size: 48, color: AppColors.mutedLight),
              const SizedBox(height: Space.lg),
              Text('قريبًا', style: AppText.title()),
              const SizedBox(height: Space.xs),
              Text(
                'تُضاف الأذكار بعد مراجعة نصوصها ومصادرها.',
                style: AppText.caption(),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
