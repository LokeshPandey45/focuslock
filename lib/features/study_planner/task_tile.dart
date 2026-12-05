import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../focus_sessions/focus_setup_sheet.dart';

/// Reusable task row: checkbox, subject colour, minutes, focus + menu actions.
class TaskTile extends ConsumerWidget {
  const TaskTile(this.task, {super.key, this.big = false, this.showDate = false});
  final PlanTask task;
  final bool big; // kid-friendly larger checkbox
  final bool showDate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.read(appControllerProvider);
    final s = c.subjectById(task.subjectId);
    final color = s == null ? Theme.of(context).colorScheme.primary : Color(s.color);
    final due = parseDay(task.date);
    final overdue = !task.done && due != null && dateOnly(due).isBefore(dateOnly(DateTime.now()));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: EdgeInsets.symmetric(horizontal: 8, vertical: big ? 10 : 4),
        child: Row(children: [
          Transform.scale(
            scale: big ? 1.4 : 1.1,
            child: Checkbox(
              value: task.done,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
              onChanged: (_) async {
                await c.toggleTask(task.id);
                if (!task.done || !context.mounted) return;
                if (c.profile?.isChild == true) toast(context, task.kind == TaskKind.homework ? '+3 stars! Great job ⭐' : '+1 star!');
              },
            ),
          ),
          Container(width: 4, height: 34, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(4))),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                task.title,
                style: TextStyle(
                  fontSize: big ? 17 : 15,
                  fontWeight: FontWeight.w600,
                  decoration: task.done ? TextDecoration.lineThrough : null,
                  color: task.done ? Theme.of(context).colorScheme.onSurfaceVariant : null,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                [
                  task.kind.label,
                  fmtMinutes(task.minutes),
                  if (showDate || overdue) (overdue ? 'overdue · ${task.date}' : task.date),
                  if (task.score != null) 'score ${task.score}%',
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: overdue ? AppColors.danger : Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
          if (!task.done)
            IconButton(
              tooltip: 'Focus on this',
              icon: const Icon(Icons.play_circle_fill_rounded),
              color: Theme.of(context).colorScheme.primary,
              onPressed: () => showFocusSetup(context, ref, subjectId: task.subjectId, label: task.title, minutes: task.minutes),
            ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              final now = DateTime.now();
              switch (v) {
                case 'today':
                  await c.rescheduleTask(task.id, now);
                case 'tomorrow':
                  await c.rescheduleTask(task.id, now.add(const Duration(days: 1)));
                case 'pick':
                  final d = await showDatePicker(
                    context: context,
                    firstDate: now.subtract(const Duration(days: 30)),
                    lastDate: now.add(const Duration(days: 730)),
                    initialDate: due ?? now,
                  );
                  if (d != null) await c.rescheduleTask(task.id, d);
                case 'score':
                  if (!context.mounted) return;
                  final input = await askText(context, 'Mock test score (%)', number: true, initial: task.score?.toString() ?? '');
                  final n = int.tryParse(input ?? '');
                  if (n != null) {
                    task.score = n.clamp(0, 100).toInt();
                    await c.saveTask(task);
                  }
                case 'delete':
                  await c.deleteTask(task.id);
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(value: 'today', child: Text('Move to today')),
              const PopupMenuItem(value: 'tomorrow', child: Text('Move to tomorrow')),
              const PopupMenuItem(value: 'pick', child: Text('Pick a date…')),
              if (task.kind == TaskKind.mockTest) const PopupMenuItem(value: 'score', child: Text('Add score')),
              const PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ]),
      ),
    );
  }
}

/// Dialog to add a task / homework / mock test.
Future<void> showAddTask(BuildContext context, WidgetRef ref, {DateTime? date, TaskKind? kind}) async {
  final c = ref.read(appControllerProvider);
  final p = c.profile!;
  final title = TextEditingController();
  var minutes = p.isChild ? 15 : 30;
  var k = kind ?? (p.isChild ? TaskKind.homework : (p.mode == UserMode.work ? TaskKind.work : TaskKind.study));
  var d = date ?? DateTime.now();
  String? subjectId;
  final kinds = p.isChild
      ? [TaskKind.homework, TaskKind.reading, TaskKind.revision, TaskKind.study]
      : p.mode == UserMode.work
          ? [TaskKind.work, TaskKind.learning, TaskKind.reading]
          : [TaskKind.study, TaskKind.revision, TaskKind.coding, TaskKind.mockTest, TaskKind.reading];
  if (!kinds.contains(k)) k = kinds.first;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: SingleChildScrollView(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k == TaskKind.homework ? 'Add homework' : 'Add task',
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            TextField(controller: title, autofocus: true, decoration: const InputDecoration(labelText: 'Title')),
            const SizedBox(height: 12),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final x in kinds) ChoiceChip(label: Text(x.label), selected: k == x, onSelected: (_) => setState(() => k = x)),
            ]),
            if (c.mySubjects.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String?>(
                initialValue: subjectId,
                decoration: const InputDecoration(labelText: 'Subject'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('None')),
                  for (final s in c.mySubjects) DropdownMenuItem<String?>(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) => setState(() => subjectId = v),
              ),
            ],
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.event_rounded),
                  label: Text(k == TaskKind.homework ? 'Due ${dayKey(d)}' : dayKey(d)),
                  onPressed: () async {
                    final x = await showDatePicker(
                      context: ctx,
                      firstDate: DateTime.now().subtract(const Duration(days: 1)),
                      lastDate: DateTime.now().add(const Duration(days: 730)),
                      initialDate: d,
                    );
                    if (x != null) setState(() => d = x);
                  },
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<int>(
                  initialValue: minutes,
                  decoration: const InputDecoration(labelText: 'Minutes'),
                  items: [for (final m in [10, 15, 20, 30, 45, 60, 90, 120]) DropdownMenuItem(value: m, child: Text('$m'))],
                  onChanged: (v) => setState(() => minutes = v ?? minutes),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  if (title.text.trim().isEmpty) return;
                  await c.addTask(title: title.text, date: d, minutes: minutes, kind: k, subjectId: subjectId);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Add'),
              ),
            ),
          ]),
        ),
      ),
    ),
  );
}
