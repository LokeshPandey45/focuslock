import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../app_blocking/permission_banner.dart';
import '../focus_sessions/focus_setup_sheet.dart';
import '../motivation/motivation_screen.dart';
import '../study_planner/task_tile.dart';

/// Picks a different dashboard for each user mode.
class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile;
    if (p == null) return const SizedBox.shrink();
    return Scaffold(
      body: SafeArea(
        child: switch (p.mode) {
          UserMode.primary => _PrimaryDashboard(c: c, p: p),
          UserMode.middle => _MiddleDashboard(c: c, p: p),
          UserMode.career => _CareerDashboard(c: c, p: p),
          UserMode.work => _WorkDashboard(c: c, p: p),
        },
      ),
    );
  }
}

String _greeting() {
  final h = DateTime.now().hour;
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}

// ---------------------------------------------------------------- shared pieces

class _TopBar extends ConsumerWidget {
  const _TopBar(this.p);
  final Profile p;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 12),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.mode.label, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            Text('${_greeting()}, ${p.name}!', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          ]),
        ),
        IconButton.filledTonal(
          tooltip: 'Calendar',
          onPressed: () => context.push('/calendar'),
          icon: const Icon(Icons.calendar_month_rounded),
        ),
        const SizedBox(width: 6),
        IconButton.filledTonal(
          tooltip: 'Switch profile',
          onPressed: () => context.push('/profiles'),
          icon: const Icon(Icons.switch_account_rounded),
        ),
      ]),
    );
  }
}

class _StartFocusButton extends ConsumerWidget {
  const _StartFocusButton({this.label = 'Start Focus', this.big = false});
  final String label;
  final bool big;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: SizedBox(
        width: double.infinity,
        height: big ? 64 : 54,
        child: FilledButton.icon(
          icon: Icon(Icons.play_arrow_rounded, size: big ? 32 : 24),
          label: Text(label, style: TextStyle(fontSize: big ? 20 : 16)),
          onPressed: () => showFocusSetup(context, ref),
        ),
      ),
    );
  }
}

class _ScheduleChip extends StatelessWidget {
  const _ScheduleChip(this.c);
  final AppController c;
  @override
  Widget build(BuildContext context) {
    final s = c.activeSchedule;
    if (s == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        color: AppColors.primary.withValues(alpha: 0.08),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          const Icon(Icons.lock_rounded, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text('"${s.name}" is active until ${fmtMinOfDay(s.endMin)} – distracting apps are blocked')),
        ]),
      ),
    );
  }
}

/// Child profiles: shows whether apps are locked or free time is running; otherwise the schedule chip.
class _LockChip extends StatelessWidget {
  const _LockChip(this.c, this.p);
  final AppController c;
  final Profile p;
  @override
  Widget build(BuildContext context) {
    final ends = p.freeTimeEnds;
    if (ends == null && !p.alwaysBlock) return _ScheduleChip(c);
    final free = ends != null;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        color: (free ? AppColors.success : AppColors.primary).withValues(alpha: 0.08),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Icon(free ? Icons.lock_open_rounded : Icons.lock_rounded, color: free ? AppColors.success : AppColors.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(ends != null
                ? 'Free time until ${TimeOfDay.fromDateTime(ends).format(context)}'
                : 'YouTube & games are locked. Finish study, then ask a parent for free time.'),
          ),
        ]),
      ),
    );
  }
}

class _QuickBlock extends ConsumerWidget {
  const _QuickBlock(this.p);
  final Profile p;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final apps = p.blockedApps.take(5).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader('Blocked during focus', action: p.isChild ? null : 'Edit', onAction: () => context.push('/select-apps')),
      AppCard(
        child: apps.isEmpty
            ? const Text('No apps selected yet.')
            : Row(children: [
                for (final a in apps)
                  Expanded(
                    child: Column(children: [
                      AppIconView(a, size: 40),
                      const SizedBox(height: 6),
                      Text(ref.read(appControllerProvider).appName(a),
                          style: const TextStyle(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ]),
                  ),
                if (p.blockedApps.length > 5)
                  Expanded(child: Text('+${p.blockedApps.length - 5}', textAlign: TextAlign.center)),
              ]),
      ),
    ]);
  }
}

class _TodayPlan extends StatelessWidget {
  const _TodayPlan(this.c, {this.big = false, this.title = "Today's plan"});
  final AppController c;
  final bool big;
  final String title;
  @override
  Widget build(BuildContext context) {
    final list = c.tasksOn(DateTime.now());
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(title, action: 'Planner', onAction: () => context.go('/plan')),
      if (list.isEmpty)
        EmptyState(
          icon: Icons.checklist_rounded,
          title: 'Nothing planned for today',
          message: 'Create today\'s plan from your subjects, or add tasks yourself.',
          action: 'Plan my day',
          onAction: () async {
            final n = await c.generateToday();
            if (context.mounted) toast(context, n == 0 ? 'Add subjects first (Goals tab)' : 'Added $n tasks');
          },
        )
      else
        for (final t in list.take(6)) TaskTile(t, big: big),
    ]);
  }
}

class _FocusSummary extends StatelessWidget {
  const _FocusSummary(this.c, this.p);
  final AppController c;
  final Profile p;
  @override
  Widget build(BuildContext context) {
    final mins = c.todayMinutes;
    final target = p.dailyTargetMinutes <= 0 ? 60 : p.dailyTargetMinutes;
    return AppCard(
      child: Row(children: [
        RingProgress(
          value: mins / target,
          size: 76,
          child: Icon(Icons.timer_rounded, color: Theme.of(context).colorScheme.primary, size: 30),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text("Today's focus time", style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
            Text(fmtMinutes(mins), style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
            Text('Target ${fmtMinutes(target)} · ${c.sessionsOn(DateTime.now()).length} sessions',
                style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- PRIMARY (Classes 1-5)

class _PrimaryDashboard extends StatelessWidget {
  const _PrimaryDashboard({required this.c, required this.p});
  final AppController c;
  final Profile p;
  @override
  Widget build(BuildContext context) {
    Reward? next;
    for (final r in c.myRewards) {
      if (next == null || (r.cost > p.points && (next.cost <= p.points || r.cost < next.cost))) next = r;
    }
    return PageBody(children: [
      _TopBar(p),
      GradientHeader(
        mode: p.mode,
        title: 'Hi ${p.name}!',
        subtitle: 'You have ${p.points} stars. Finish homework to earn more!',
        icon: Icons.star_rounded,
      ),
      const _StartFocusButton(label: 'Start study time', big: true),
      const ThoughtCard(),
      const PermissionBanner(),
      _LockChip(c, p),
      _TodayPlan(c, big: true, title: 'My homework today'),
      if (next != null) ...[
        const SectionHeader('Next reward'),
        AppCard(
          onTap: () => context.go('/goals'),
          child: Row(children: [
            const Icon(Icons.card_giftcard_rounded, color: AppColors.star, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(next.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                const SizedBox(height: 6),
                ThinProgress(p.points / (next.cost == 0 ? 1 : next.cost), color: AppColors.star),
                const SizedBox(height: 4),
                Text('${p.points} / ${next.cost} stars', style: const TextStyle(fontSize: 12)),
              ]),
            ),
          ]),
        ),
      ],
      const SectionHeader('My subjects'),
      Wrap(spacing: 10, runSpacing: 10, children: [
        for (final s in c.mySubjects)
          ActionChip(
            avatar: CircleAvatar(backgroundColor: Color(s.color), radius: 8),
            label: Text(s.name),
            onPressed: () => context.push('/subject/${s.id}'),
          ),
      ]),
      const SizedBox(height: 16),
      OutlinedButton.icon(
        onPressed: () => context.push('/parent'),
        icon: const Icon(Icons.family_restroom_rounded),
        label: const Text('Parent dashboard'),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- MIDDLE (Classes 6-8)

class _MiddleDashboard extends StatelessWidget {
  const _MiddleDashboard({required this.c, required this.p});
  final AppController c;
  final Profile p;
  @override
  Widget build(BuildContext context) {
    final soon = c.homework.where((t) => !t.done).take(4).toList();
    final exams = c.myGoals.where((g) => g.targetDate != null).toList();
    return PageBody(children: [
      _TopBar(p),
      GradientHeader(
        mode: p.mode,
        title: '${c.streak}-day streak',
        subtitle: '${fmtMinutes(c.todayMinutes)} studied today · ${p.points} points',
        icon: Icons.local_fire_department_rounded,
      ),
      const ThoughtCard(),
      const _StartFocusButton(),
      const PermissionBanner(),
      _LockChip(c, p),
      const SizedBox(height: 4),
      SectionHeader('Homework due', action: 'All', onAction: () => context.push('/homework')),
      if (soon.isEmpty)
        const EmptyState(icon: Icons.task_alt_rounded, title: 'No pending homework', message: 'Add homework with its due date.')
      else
        for (final t in soon) TaskTile(t, showDate: true),
      if (exams.isNotEmpty) ...[
        const SectionHeader('Exam countdown'),
        for (final g in exams.take(3)) _CountdownCard(c: c, g: g),
      ],
      const SectionHeader('Subjects'),
      for (final s in c.mySubjects) _SubjectProgress(s),
    ]);
  }
}

// ---------------------------------------------------------------- CAREER / HIGH SCHOOL

class _CareerDashboard extends StatelessWidget {
  const _CareerDashboard({required this.c, required this.p});
  final AppController c;
  final Profile p;
  @override
  Widget build(BuildContext context) {
    return PageBody(children: [
      _TopBar(p),
      GradientHeader(
        mode: p.mode,
        title: 'Study smart, grow big',
        subtitle: 'Streak ${c.streak} days · ${c.completedSessions} sessions completed',
        icon: Icons.rocket_launch_rounded,
      ),
      const ThoughtCard(),
      const SizedBox(height: 14),
      _FocusSummary(c, p),
      const _StartFocusButton(),
      const PermissionBanner(),
      _ScheduleChip(c),
      if (c.myGoals.isNotEmpty) ...[
        SectionHeader('Roadmaps', action: 'All goals', onAction: () => context.go('/goals')),
        for (final g in c.myGoals.take(3)) _CountdownCard(c: c, g: g),
      ],
      _TodayPlan(c),
      _QuickBlock(p),
    ]);
  }
}

// ---------------------------------------------------------------- WORK

class _WorkDashboard extends StatelessWidget {
  const _WorkDashboard({required this.c, required this.p});
  final AppController c;
  final Profile p;
  @override
  Widget build(BuildContext context) {
    final deep = c.sessionsOn(DateTime.now()).where((s) => s.type == SessionType.deepWork).toList();
    return PageBody(children: [
      _TopBar(p),
      GradientHeader(
        mode: p.mode,
        title: 'Deep work today',
        subtitle: '${fmtMinutes(deep.fold<int>(0, (a, s) => a + s.minutes))} in ${deep.length} deep-work blocks',
        icon: Icons.bolt_rounded,
      ),
      const ThoughtCard(),
      const _StartFocusButton(label: 'Start deep work'),
      const PermissionBanner(),
      _ScheduleChip(c),
      _TodayPlan(c, title: 'Work checklist'),
      const SizedBox(height: 4),
      TwoUp(
        StatTile(icon: Icons.task_alt_rounded, color: AppColors.success, value: '${(c.weeklyTaskCompletion * 100).round()}%', label: 'Tasks done (7d)'),
        StatTile(icon: Icons.block_rounded, color: AppColors.danger, value: '${c.blockedInLast(7)}', label: 'Distractions blocked'),
      ),
      if (c.myGoals.isNotEmpty) ...[
        SectionHeader('Learning & certifications', action: 'Goals', onAction: () => context.go('/goals')),
        for (final g in c.myGoals.take(3)) _CountdownCard(c: c, g: g),
      ],
      SectionHeader('Schedules', action: 'Manage', onAction: () => context.push('/schedules')),
      for (final s in c.mySchedules)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(children: [
              Icon(s.enabled ? Icons.lock_clock_rounded : Icons.lock_open_rounded,
                  color: s.enabled ? AppColors.primary : null),
              const SizedBox(width: 10),
              Expanded(child: Text('${s.name} · ${fmtMinOfDay(s.startMin)} – ${fmtMinOfDay(s.endMin)}')),
            ]),
          ),
        ),
      _QuickBlock(p),
    ]);
  }
}

// ---------------------------------------------------------------- small cards

class _CountdownCard extends StatelessWidget {
  const _CountdownCard({required this.c, required this.g});
  final AppController c;
  final Goal g;
  @override
  Widget build(BuildContext context) {
    final left = g.daysLeft(DateTime.now());
    final prog = c.goalProgress(g.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: () => context.push('/goal/${g.id}'),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(g.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 8),
              ThinProgress(prog),
              const SizedBox(height: 4),
              Text('${(prog * 100).round()}% complete · ${g.kind.label}', style: const TextStyle(fontSize: 12)),
            ]),
          ),
          if (left != null) ...[
            const SizedBox(width: 14),
            Column(children: [
              Text(left < 0 ? 'Done' : '$left',
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: left <= 7 ? AppColors.danger : AppColors.primary)),
              Text(left < 0 ? '' : 'days left', style: const TextStyle(fontSize: 11)),
            ]),
          ],
        ]),
      ),
    );
  }
}

class _SubjectProgress extends StatelessWidget {
  const _SubjectProgress(this.s);
  final Subject s;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => context.push('/subject/${s.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          CircleAvatar(radius: 6, backgroundColor: Color(s.color)),
          const SizedBox(width: 10),
          Expanded(child: Text(s.name, style: const TextStyle(fontWeight: FontWeight.w600))),
          SizedBox(width: 90, child: ThinProgress(s.progress, color: Color(s.color))),
          const SizedBox(width: 8),
          Text('${s.doneCount}/${s.topics.length}', style: const TextStyle(fontSize: 12)),
        ]),
      ),
    );
  }
}
