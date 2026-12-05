import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Goals & study roadmaps (exams, interviews, certifications, work goals).
class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final loose = c.mySubjects.where((s) => s.goalId == null || c.goalById(s.goalId) == null).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Goals & roadmaps')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddGoal(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Goal'),
      ),
      body: PageBody(children: [
        if (c.myGoals.isEmpty)
          EmptyState(
            icon: Icons.flag_rounded,
            title: 'Create your first goal',
            message: 'Example: "Prepare for .NET Architect interview", "Class 10 board exams", "AZ-305 certification".',
            action: 'Create goal',
            onAction: () => showAddGoal(context, ref),
          ),
        for (final g in c.myGoals) _GoalCard(c: c, g: g),
        SectionHeader('Subjects without a goal', action: 'Add subject', onAction: () => addSubjectDialog(context, ref, null)),
        if (loose.isEmpty)
          Text('None', style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))
        else
          for (final s in loose) SubjectRow(s),
        const SizedBox(height: 80),
      ]),
    );
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({required this.c, required this.g});
  final AppController c;
  final Goal g;
  @override
  Widget build(BuildContext context) {
    final left = g.daysLeft(DateTime.now());
    final prog = c.goalProgress(g.id);
    final subs = c.subjectsOfGoal(g.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AppCard(
        onTap: () => context.push('/goal/${g.id}'),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Chip(label: Text(g.kind.label), visualDensity: VisualDensity.compact),
            const Spacer(),
            if (left != null)
              Text(left < 0 ? 'Date passed' : '$left days left',
                  style: TextStyle(fontWeight: FontWeight.w700, color: left <= 7 ? AppColors.danger : AppColors.primary)),
          ]),
          const SizedBox(height: 6),
          Text(g.title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          ThinProgress(prog),
          const SizedBox(height: 6),
          Text('${(prog * 100).round()}% · ${subs.length} subjects · '
              '${subs.fold<int>(0, (a, s) => a + s.doneCount)}/${subs.fold<int>(0, (a, s) => a + s.topics.length)} topics'),
        ]),
      ),
    );
  }
}

class SubjectRow extends StatelessWidget {
  const SubjectRow(this.s, {super.key});
  final Subject s;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        onTap: () => context.push('/subject/${s.id}'),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(children: [
          Container(width: 10, height: 36, decoration: BoxDecoration(color: Color(s.color), borderRadius: BorderRadius.circular(5))),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              ThinProgress(s.progress, color: Color(s.color), height: 6),
            ]),
          ),
          const SizedBox(width: 12),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('${s.doneCount}/${s.topics.length}', style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('${s.dailyMinutes}m/day', style: const TextStyle(fontSize: 11)),
          ]),
        ]),
      ),
    );
  }
}

Future<void> showAddGoal(BuildContext context, WidgetRef ref) async {
  final c = ref.read(appControllerProvider);
  final title = TextEditingController();
  var kind = c.mode == UserMode.work ? GoalKind.certification : (c.profile?.isChild == true ? GoalKind.exam : GoalKind.interview);
  DateTime? date;
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('New goal', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextField(controller: title, autofocus: true, decoration: const InputDecoration(labelText: 'Goal title')),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in GoalKind.values)
              ChoiceChip(label: Text(k.label), selected: kind == k, onSelected: (_) => setState(() => kind = k)),
          ]),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            icon: const Icon(Icons.event_rounded),
            label: Text(date == null ? 'Exam / target date (optional)' : 'Target: ${dayKey(date!)}'),
            onPressed: () async {
              final d = await showDatePicker(
                context: ctx,
                firstDate: DateTime.now(),
                lastDate: DateTime.now().add(const Duration(days: 1095)),
                initialDate: DateTime.now().add(const Duration(days: 30)),
              );
              if (d != null) setState(() => date = d);
            },
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () async {
                if (title.text.trim().isEmpty) return;
                final g = await c.addGoal(title.text, kind, date == null ? null : dayKey(date!));
                if (ctx.mounted) Navigator.pop(ctx);
                if (context.mounted) context.push('/goal/${g.id}');
              },
              child: const Text('Create goal'),
            ),
          ),
        ]),
      ),
    ),
  );
}

Future<void> addSubjectDialog(BuildContext context, WidgetRef ref, String? goalId) async {
  final c = ref.read(appControllerProvider);
  final name = await askText(context, 'Subject name', hint: 'e.g. System Design, Physics, Maths');
  if (name == null || name.trim().isEmpty || !context.mounted) return;
  final mins = await askText(context, 'Daily minutes for ${name.trim()}', initial: '30', number: true);
  await c.addSubject(name, goalId: goalId, dailyMinutes: int.tryParse(mins ?? '') ?? 30);
}
