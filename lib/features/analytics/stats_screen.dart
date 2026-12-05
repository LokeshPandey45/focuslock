import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Weekly progress dashboard + distraction analytics.
class StatsScreen extends ConsumerStatefulWidget {
  const StatsScreen({super.key});
  @override
  ConsumerState<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends ConsumerState<StatsScreen> {
  int range = 7; // 1, 7, 30

  @override
  void initState() {
    super.initState();
    final c = ref.read(appControllerProvider);
    c.refreshBlockStats();
    c.loadInstalledApps();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final now = DateTime.now();
    final days = c.lastDays(range == 1 ? 7 : range);
    final total = range == 1 ? c.todayMinutes : days.fold<int>(0, (a, b) => a + b);
    final labels = range == 30
        ? List.generate(30, (i) => (i % 5 == 4) ? '${now.subtract(Duration(days: 29 - i)).day}' : '')
        : List.generate(7, (i) => weekdayShort[now.subtract(Duration(days: 6 - i)).weekday - 1]);
    final from = dateOnly(now).subtract(Duration(days: range - 1));
    final sessions = c.mySessions.where((s) => !s.start.isBefore(from)).toList();
    final interrupted = sessions.where((s) => !s.completed).length;
    final improvement = c.weeklyImprovement;
    final top = c.topBlocked(range);
    final blocked = c.blockedInLast(range);

    // minutes per subject in range
    final perSubject = <String, int>{};
    for (final s in sessions) {
      final name = c.subjectById(s.subjectId)?.name ?? s.type.label;
      perSubject[name] = (perSubject[name] ?? 0) + s.minutes;
    }
    final subjectList = perSubject.entries.toList()..sort((a, b) => b.value.compareTo(a.value));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Your progress'),
        actions: [IconButton(onPressed: () => context.push('/achievements'), icon: const Icon(Icons.emoji_events_outlined))],
      ),
      body: PageBody(children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(value: 1, label: Text('Today')),
            ButtonSegment(value: 7, label: Text('This week')),
            ButtonSegment(value: 30, label: Text('30 days')),
          ],
          selected: {range},
          onSelectionChanged: (s) => setState(() => range = s.first),
        ),
        const SizedBox(height: 14),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.timer_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(range == 1 ? 'Focus time today' : 'Focus time', style: const TextStyle(fontWeight: FontWeight.w600)),
              const Spacer(),
              if (improvement != null && range == 7)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: (improvement >= 0 ? AppColors.success : AppColors.danger).withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text('${improvement >= 0 ? '↑' : '↓'} ${improvement.abs()}% vs last week',
                      style: TextStyle(fontSize: 12, color: improvement >= 0 ? AppColors.success : AppColors.danger)),
                ),
            ]),
            const SizedBox(height: 4),
            Text(fmtMinutes(total), style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            MiniBarChart(values: days, labels: labels),
          ]),
        ),
        const SizedBox(height: 12),
        TwoUp(
          StatTile(icon: Icons.local_fire_department_rounded, color: AppColors.warning, value: '${c.streak}', label: 'Day streak'),
          StatTile(icon: Icons.check_circle_rounded, color: AppColors.success, value: '${sessions.length - interrupted}', label: 'Sessions completed'),
        ),
        const SizedBox(height: 12),
        TwoUp(
          StatTile(icon: Icons.cancel_rounded, color: AppColors.danger, value: '$interrupted', label: 'Interrupted'),
          StatTile(
              icon: Icons.task_alt_rounded,
              color: AppColors.blue,
              value: '${(c.weeklyTaskCompletion * 100).round()}%',
              label: 'Tasks done (7d)'),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Row(children: [
            const Icon(Icons.calendar_today_rounded, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(child: Text('Most productive day: ${c.mostProductiveDay ?? 'not enough data yet'}')),
          ]),
        ),
        if (subjectList.isNotEmpty) ...[
          const SectionHeader('Where your time went'),
          AppCard(
            child: Column(children: [
              for (final e in subjectList.take(6))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(children: [
                    SizedBox(width: 120, child: Text(e.key, maxLines: 1, overflow: TextOverflow.ellipsis)),
                    Expanded(child: ThinProgress(e.value / subjectList.first.value)),
                    const SizedBox(width: 10),
                    Text(fmtMinutes(e.value), style: const TextStyle(fontSize: 12)),
                  ]),
                ),
            ]),
          ),
        ],
        const SectionHeader('Distraction analytics'),
        if (!c.blocker.isSupported)
          const Text('Blocked-attempt statistics are measured by the Android app.')
        else ...[
          AppCard(
            child: Row(children: [
              const Icon(Icons.block_rounded, color: AppColors.danger, size: 30),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('$blocked blocked attempts', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                  const Text('Measured on this phone (not estimated)', style: TextStyle(fontSize: 12)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 8),
          for (final e in top.take(6))
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                child: Row(children: [
                  AppIconView(e.key, size: 32),
                  const SizedBox(width: 12),
                  Expanded(child: Text(e.key.endsWith('#reels') ? '${c.appName(e.key)} Reels/Shorts' : c.appName(e.key))),
                  Text('${e.value} tries', style: const TextStyle(fontWeight: FontWeight.w600)),
                ]),
              ),
            ),
          Text(
            'Time spent inside distracting apps needs Android Usage Access and will be added in a later version.',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
        ],
        const SectionHeader('Recent sessions'),
        if (c.mySessions.isEmpty)
          const Text('No sessions yet.')
        else
          for (final s in c.mySessions.reversed.take(10))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(s.completed ? Icons.check_circle : Icons.cancel, color: s.completed ? AppColors.success : AppColors.danger),
              title: Text('${s.type.label}${c.subjectById(s.subjectId) != null ? ' · ${c.subjectById(s.subjectId)!.name}' : ''}'),
              subtitle: Text('${dayKey(s.start)} · ${fmtMinutes(s.minutes)} of ${fmtMinutes(s.plannedMinutes)}'),
            ),
        const SizedBox(height: 32),
      ]),
    );
  }
}
