import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../study_planner/task_tile.dart';
import 'goals_screen.dart';

/// Roadmap for one goal: countdown, subjects, smart plan, mock tests.
class GoalDetailScreen extends ConsumerWidget {
  const GoalDetailScreen({super.key, required this.goalId});
  final String goalId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final g = c.goalById(goalId);
    if (g == null) return const Scaffold(body: Center(child: Text('Goal not found')));
    final subs = c.subjectsOfGoal(g.id);
    final subIds = subs.map((s) => s.id).toSet();
    final mocks = c.myTasks.where((t) => t.kind == TaskKind.mockTest && subIds.contains(t.subjectId)).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    final left = g.daysLeft(DateTime.now());
    final prog = c.goalProgress(g.id);
    final pending = subs.fold<int>(0, (a, s) => a + s.topics.where((t) => !t.done).length);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Roadmap'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'rename') {
                final t = await askText(context, 'Goal title', initial: g.title);
                if (t != null && t.trim().isNotEmpty) {
                  g.title = t.trim();
                  await c.updateGoal(g);
                }
              } else if (v == 'date') {
                final d = await showDatePicker(
                  context: context,
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now().add(const Duration(days: 1095)),
                  initialDate: parseDay(g.targetDate) ?? DateTime.now().add(const Duration(days: 30)),
                );
                if (d != null) {
                  g.targetDate = dayKey(d);
                  await c.updateGoal(g);
                }
              } else if (v == 'delete') {
                if (await confirm(context, 'Delete goal?', 'Subjects stay, they are just unlinked.', ok: 'Delete')) {
                  await c.deleteGoal(g.id);
                  if (context.mounted) context.pop();
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'date', child: Text('Change target date')),
              PopupMenuItem(value: 'delete', child: Text('Delete goal')),
            ],
          ),
        ],
      ),
      body: PageBody(children: [
        GradientHeader(
          mode: c.mode,
          title: g.title,
          subtitle: [
            g.kind.label,
            if (left != null) (left < 0 ? 'target date passed' : '$left days left'),
            '$pending topics pending',
          ].join(' · '),
          trailing: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: prog,
                minHeight: 8,
                color: Colors.white,
                backgroundColor: Colors.white.withValues(alpha: 0.25),
              ),
            ),
            const SizedBox(height: 6),
            Text('${(prog * 100).round()}% complete', style: const TextStyle(color: Colors.white)),
          ]),
        ),
        const SizedBox(height: 14),
        FilledButton.icon(
          icon: const Icon(Icons.auto_awesome_rounded),
          label: Text(left != null && left > 0 ? 'Create study plan until target date' : 'Create 14-day study plan'),
          onPressed: () async {
            final n = await c.generatePlan(goalId: g.id);
            if (context.mounted) toast(context, n == 0 ? 'Add topics to the subjects first' : 'Added $n tasks to your planner');
          },
        ),
        const SizedBox(height: 4),
        Text('Spreads pending topics across days within your daily target (${fmtMinutes(c.profile?.dailyTargetMinutes ?? 120)}) and adds revision. Works offline.',
            style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        SectionHeader('Subjects', action: 'Add', onAction: () => addSubjectDialog(context, ref, g.id)),
        if (subs.isEmpty)
          EmptyState(
            icon: Icons.library_books_rounded,
            title: 'Add subjects',
            message: 'For example C#, ASP.NET Core, Azure, System Design, SQL, Design Patterns.',
            action: 'Add subject',
            onAction: () => addSubjectDialog(context, ref, g.id),
          )
        else
          for (final s in subs) SubjectRow(s),
        SectionHeader('Mock tests', action: 'Add', onAction: () => showAddTask(context, ref, kind: TaskKind.mockTest)),
        if (mocks.isEmpty)
          Text('No mock tests yet. Add one and record the score after you take it.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))
        else ...[
          if (mocks.any((m) => m.score != null))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                'Average score: ${(mocks.where((m) => m.score != null).fold<int>(0, (a, m) => a + m.score!) / mocks.where((m) => m.score != null).length).round()}%',
                style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.success),
              ),
            ),
          for (final m in mocks) TaskTile(m, showDate: true),
        ],
        const SizedBox(height: 40),
      ]),
    );
  }
}
