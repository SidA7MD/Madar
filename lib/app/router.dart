import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/adhkar/adhkar_home_screen.dart';
import '../features/adhkar/adhkar_reader_screen.dart';
import '../features/alarms/alarm_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/times/times_screen.dart';
import '../features/today/today_screen.dart';

GoRouter buildRouter({String initialLocation = '/today'}) => GoRouter(
      initialLocation: initialLocation,
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) => AppShell(shell: shell),
          branches: [
            StatefulShellBranch(
              routes: [GoRoute(path: '/today', builder: (_, _) => const TodayScreen())],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/adhkar',
                  builder: (_, _) => const AdhkarHomeScreen(),
                  routes: [
                    GoRoute(
                      path: ':id',
                      builder: (_, state) => AdhkarReaderScreen(categoryId: state.pathParameters['id']!),
                    ),
                  ],
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [GoRoute(path: '/times', builder: (_, _) => const TimesScreen())],
            ),
          ],
        ),
        GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
        GoRoute(
          path: '/alarm',
          builder: (_, state) => AlarmScreen(
            prayerId: int.tryParse(state.uri.queryParameters['p'] ?? '') ?? 0,
            early: state.uri.queryParameters['e'] == '1',
          ),
        ),
      ],
    );

/// Three tabs: today, adhkar, times. In RTL the first tab sits on the right.
class AppShell extends StatelessWidget {
  const AppShell({super.key, required this.shell});

  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: (i) => shell.goBranch(i, initialLocation: i == shell.currentIndex),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.wb_sunny_outlined),
            selectedIcon: Icon(Icons.wb_sunny_rounded),
            label: 'اليوم',
          ),
          NavigationDestination(
            icon: Icon(Icons.menu_book_outlined),
            selectedIcon: Icon(Icons.menu_book_rounded),
            label: 'الأذكار',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule_rounded),
            label: 'الأوقات',
          ),
        ],
      ),
    );
  }
}
