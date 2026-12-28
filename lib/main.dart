import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/app.dart';
import 'core/storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Settings and prayers are needed for the first frame; both are tiny.
  final results = await Future.wait([
    SharedPreferences.getInstance(),
    initializeDateFormatting('ar'),
  ]);

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(results[0] as SharedPreferences),
      ],
      child: const MadarApp(),
    ),
  );
}
