import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import 'task_tile.dart';

/// Daily planner: a week strip, tasks for the chosen day, overdue tasks and plan generation.
class PlannerScreen extends ConsumerStatefulWidget {
  const PlannerScreen({super.key});
  @override
  ConsumerState<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends ConsumerState<PlannerScreen> {
  DateTime day = dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile;
    if (p == null) return const SizedBox.shrink();
    final today = dateOnly(DateTime.now());
    final start = day.subtract(Duration(days: day.weekday - 1));
    final list = c.tasksOn(day);
    final planned = list.fold<int>(0, (a, t) => a + t.minutes);
    final doneMin = list.where((t) => t.done).fold<int>(0, (a, t) => a + t.minutes);
    final overdue = c.overdueTasks;

    return Scaffold(
      appBar: AppBar(
        title: Text(p.isChild ? 'My study plan' : 'Daily planner'),
        actions: [
          if (p.isChild || p.mode == UserMode.middle)
            IconButton(tooltip: 'Homework', onPressed: () => context.push('/homework'), icon: const Icon(Icons.menu_book_rounded)),
          IconButton(tooltip: 'Calendar', onPressed: () => context.push('/calendar'), icon: const Icon(Icons.calendar_month_rounded)),
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'today') {
                final n = await c.generateToday();
                if (context.mounted) toast(context, n == 0 ? 'Nothing to add – add subjects first' : 'Added $n tasks for today');
              } else if (v == 'smart') {
                final n = await c.generatePlan(days: 14);
                if (context.mounted) toast(context, 'Smart plan added $n tasks over the next 2 weeks');
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'today', child: Text("Plan today from my subjects")),
              PopupMenuItem(value: 'smart', child: Text('Smart plan: next 14 days')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddTask(context, ref, date: day),
        icon: const Icon(Icons.add),
        label: Text(p.isChild ? 'Homework' : 'Task'),
      ),
      body: PageBody(children: [
        SizedBox(
          height: 74,
          child: Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(child: _dayChip(c, start.add(Duration(days: i)), today)),
          ]),
        ),
        Row(children: [
          IconButton(onPressed: () => setState(() => day = day.subtract(const Duration(days: 7))), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: Text(
              day == today ? 'Today' : '${weekdayNames[day.weekday - 1]}, ${dayKey(day)}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          IconButton(onPressed: () => setState(() => day = day.add(const Duration(days: 7))), icon: const Icon(Icons.chevron_right)),
        ]),
        if (list.isNotEmpty) ...[
          ThinProgress(planned == 0 ? 0 : doneMin / planned),
          const SizedBox(height: 6),
          Text('${fmtMinutes(doneMin)} of ${fmtMinutes(planned)} done · daily target ${fmtMinutes(p.dailyTargetMinutes)}',
              style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 12),
        ],
        if (overdue.isNotEmpty && day == today) ...[
          AppCard(
            child: Row(children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.orange),
              const SizedBox(width: 10),
              Expanded(child: Text('${overdue.length} overdue tasks')),
              TextButton(
                onPressed: () async {
                  final n = await c.moveOverdueToToday();
                  if (context.mounted) toast(context, 'Moved $n tasks to today');
                },
                child: const Text('Move to today'),
              ),
            ]),
          ),
          const SizedBox(height: 12),
        ],
        if (list.isEmpty)
          EmptyState(
            icon: Icons.event_available_rounded,
            title: 'No tasks on this day',
            message: 'Add a task, or let FocusLock spread your pending topics across the coming days.',
            action: 'Smart plan',
            onAction: () async {
              final n = await c.generatePlan(days: 14);
              if (context.mounted) toast(context, n == 0 ? 'Add subjects & topics in Goals first' : 'Added $n tasks');
            },
          )
        else
          for (final t in list) TaskTile(t, big: p.mode == UserMode.primary),
        const SizedBox(height: 80),
      ]),
    );
  }

  Widget _dayChip(AppController c, DateTime d, DateTime today) {
    final sel = d == day;
    final tasks = c.tasksOn(d);
    final allDone = tasks.isNotEmpty && tasks.every((t) => t.done);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => day = d),
        child: Container(
          decoration: BoxDecoration(
            color: sel ? scheme.primary : scheme.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: d == today && !sel ? scheme.primary : Colors.transparent),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(weekdayShort[d.weekday - 1], style: TextStyle(fontSize: 12, color: sel ? Colors.white : scheme.onSurfaceVariant)),
            Text('${d.day}', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: sel ? Colors.white : null)),
            Icon(allDone ? Icons.check_circle : Icons.circle, size: 7,
                color: tasks.isEmpty ? Colors.transparent : (allDone ? Colors.green : (sel ? Colors.white : scheme.primary))),
          ]),
        ),
      ),
    );
  }
}
