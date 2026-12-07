import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/achievements/achievements_screen.dart';
import '../features/analytics/stats_screen.dart';
import '../features/app_blocking/blocked_screen.dart';
import '../features/app_blocking/blocking_mode_screen.dart';
import '../features/app_blocking/protection_screen.dart';
import '../features/app_blocking/select_apps_screen.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/focus_sessions/focus_active_screen.dart';
import '../features/focus_sessions/session_complete_screen.dart';
import '../features/focus_sessions/sound_picker.dart';
import '../features/goals/goal_detail_screen.dart';
import '../features/goals/goals_screen.dart';
import '../features/goals/subject_detail_screen.dart';
import '../features/help/tour_screen.dart';
import '../features/motivation/motivation_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/parent_dashboard/parent_dashboard_screen.dart';
import '../features/parent_dashboard/parent_gate.dart';
import '../features/profiles/profiles_screen.dart';
import '../features/scheduling/schedule_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/study_planner/homework_screen.dart';
import '../features/study_planner/planner_screen.dart';
import '../shared/providers/app_controller.dart';

GoRouter buildRouter(AppController c) {
  return GoRouter(
    initialLocation: '/home',
    refreshListenable: c,
    redirect: (context, state) {
      final loc = state.matchedLocation;
      if (!c.onboarded) return loc == '/onboarding' ? null : '/onboarding';
      if (loc == '/onboarding') return c.tourSeen ? '/home' : '/tour';
      if (!c.tourSeen && !c.hasActive && loc != '/tour' && loc != '/blocked') return '/tour';
      // While a focus session runs, stay in focus mode.
      if (c.hasActive && loc != '/focus' && loc != '/blocked') return '/focus';
      if (!c.hasActive && loc == '/focus') return c.lastFinished != null ? '/complete' : '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
      GoRoute(path: '/focus', builder: (_, __) => const FocusActiveScreen()),
      GoRoute(path: '/complete', builder: (_, __) => const SessionCompleteScreen()),
      GoRoute(
        path: '/blocked',
        builder: (_, s) => BlockedScreen(package: s.uri.queryParameters['pkg'] ?? ''),
      ),
      GoRoute(path: '/select-apps', builder: (_, s) => ParentGate(child: SelectAppsScreen(profileId: s.uri.queryParameters['profile']))),
      GoRoute(path: '/schedules', builder: (_, __) => const ParentGate(child: ScheduleScreen())),
      GoRoute(path: '/sounds', builder: (_, __) => const ParentGate(child: SoundsScreen())),
      GoRoute(path: '/protection', builder: (_, __) => const ParentGate(child: ProtectionScreen())),
      GoRoute(path: '/tour', builder: (_, __) => const TourScreen()),
      GoRoute(path: '/blocking-mode', builder: (_, __) => const ParentGate(child: BlockingModeScreen())),
      GoRoute(path: '/help', builder: (_, __) => const HelpScreen()),
      GoRoute(path: '/motivation', builder: (_, __) => const MotivationScreen()),
      GoRoute(path: '/calendar', builder: (_, __) => const CalendarScreen()),
      GoRoute(path: '/homework', builder: (_, __) => const HomeworkScreen()),
      GoRoute(path: '/parent', builder: (_, __) => const ParentDashboardScreen()),
      GoRoute(path: '/achievements', builder: (_, __) => const AchievementsScreen()),
      GoRoute(path: '/profiles', builder: (_, __) => const ParentGate(child: ProfilesScreen())),
      GoRoute(path: '/goal/:id', builder: (_, s) => GoalDetailScreen(goalId: s.pathParameters['id']!)),
      GoRoute(path: '/subject/:id', builder: (_, s) => SubjectDetailScreen(subjectId: s.pathParameters['id']!)),
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) => AppShell(shell: shell),
        branches: [
          StatefulShellBranch(routes: [GoRoute(path: '/home', builder: (_, __) => const DashboardScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/plan', builder: (_, __) => const PlannerScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/goals', builder: (_, __) => const GoalsOrRewardsTab())]),
          StatefulShellBranch(routes: [GoRoute(path: '/stats', builder: (_, __) => const StatsScreen())]),
          StatefulShellBranch(routes: [GoRoute(path: '/settings', builder: (_, __) => const ParentGate(showBack: false, child: SettingsScreen()))]),
        ],
      ),
    ],
  );
}

/// Kids see Rewards in the third tab; everyone else sees Goals & Roadmaps.
class GoalsOrRewardsTab extends ConsumerWidget {
  const GoalsOrRewardsTab({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kid = ref.watch(appControllerProvider.select((c) => c.profile?.isChild ?? false));
    return kid ? const AchievementsScreen(showBack: false) : const GoalsScreen();
  }
}

/// Adaptive navigation: bottom bar on phones, side rail on tablets / desktop web.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.shell});
  final StatefulNavigationShell shell;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kid = ref.watch(appControllerProvider.select((c) => c.profile?.isChild ?? false));
    final dests = [
      (Icons.home_outlined, Icons.home_rounded, 'Home'),
      (Icons.checklist_outlined, Icons.checklist_rounded, 'Planner'),
      kid
          ? (Icons.emoji_events_outlined, Icons.emoji_events_rounded, 'Rewards')
          : (Icons.flag_outlined, Icons.flag_rounded, 'Goals'),
      (Icons.insights_outlined, Icons.insights_rounded, 'Stats'),
      (Icons.settings_outlined, Icons.settings_rounded, 'Settings'),
    ];
    void go(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);
    final wide = MediaQuery.sizeOf(context).width >= 840;
    if (wide) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: shell.currentIndex,
              onDestinationSelected: go,
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Icon(Icons.lock_clock_rounded, size: 32),
              ),
              destinations: [
                for (final d in dests)
                  NavigationRailDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: Text(d.$3)),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: shell),
          ],
        ),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: NavigationBar(
        selectedIndex: shell.currentIndex,
        onDestinationSelected: go,
        destinations: [
          for (final d in dests) NavigationDestination(icon: Icon(d.$1), selectedIcon: Icon(d.$2), label: d.$3),
        ],
      ),
    );
  }
}
