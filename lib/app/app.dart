import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/alarms/alarm_scheduler.dart';
import '../features/times/prayer_repository.dart';
import '../features/times/prayers_controller.dart';
import 'router.dart';
import 'theme.dart';

class MadarApp extends ConsumerStatefulWidget {
  const MadarApp({super.key, this.router});

  /// Built in `main()` so notification taps can navigate; built here otherwise.
  final GoRouter? router;

  @override
  ConsumerState<MadarApp> createState() => _MadarAppState();
}

class _MadarAppState extends ConsumerState<MadarApp> {
  late final GoRouter _router = widget.router ?? buildRouter();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // Sync alarms after the first frame, never before it.
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncAlarms());
    // On resume the zone may have changed or a permission been granted.
    _lifecycle = AppLifecycleListener(
      onResume: () {
        unawaited(ref.read(alarmPermissionsProvider.notifier).refresh());
        _syncAlarms();
      },
    );
  }

  void _syncAlarms() {
    unawaited(ref.read(prayerRepositoryProvider).syncAlarms(ref.read(prayersProvider)));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'مدار',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: _router,
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar')],
      // Every screen has a night header and a sand bottom bar.
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: AppColors.sand,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: child!,
      ),
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
