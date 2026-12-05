import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../study_planner/task_tile.dart';

/// Month study calendar: tasks, focus minutes and exam dates per day.
class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});
  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  DateTime month = DateTime(DateTime.now().year, DateTime.now().month);
  DateTime selected = dateOnly(DateTime.now());

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final scheme = Theme.of(context).colorScheme;
    final first = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final lead = first.weekday - 1;
    final cells = lead + daysInMonth;
    final rows = (cells / 7).ceil();
    final examDays = {for (final g in c.myGoals) if (g.targetDate != null) g.targetDate!: g.title};
    final tasks = c.tasksOn(selected);
    final mins = c.minutesOn(selected);
    const months = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];

    return Scaffold(
      appBar: AppBar(title: const Text('Study calendar')),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddTask(context, ref, date: selected),
        child: const Icon(Icons.add),
      ),
      body: PageBody(children: [
        Row(children: [
          IconButton(onPressed: () => setState(() => month = DateTime(month.year, month.month - 1)), icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: Text('${months[month.month - 1]} ${month.year}',
                textAlign: TextAlign.center, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          ),
          IconButton(onPressed: () => setState(() => month = DateTime(month.year, month.month + 1)), icon: const Icon(Icons.chevron_right)),
        ]),
        Row(children: [
          for (final d in weekdayNames)
            Expanded(child: Center(child: Text(d, style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant)))),
        ]),
        const SizedBox(height: 6),
        for (var r = 0; r < rows; r++)
          Row(children: [
            for (var col = 0; col < 7; col++) Expanded(child: _cell(c, r * 7 + col - lead + 1, daysInMonth, examDays)),
          ]),
        const SizedBox(height: 10),
        Wrap(spacing: 14, children: const [
          _Legend(color: AppColors.primary, text: 'Tasks'),
          _Legend(color: AppColors.success, text: 'Focused'),
          _Legend(color: AppColors.danger, text: 'Exam / target'),
        ]),
        SectionHeader('${weekdayNames[selected.weekday - 1]}, ${dayKey(selected)}'),
        if (examDays[dayKey(selected)] != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              color: AppColors.danger.withValues(alpha: 0.08),
              child: Row(children: [
                const Icon(Icons.flag_rounded, color: AppColors.danger),
                const SizedBox(width: 10),
                Expanded(child: Text('Target: ${examDays[dayKey(selected)]}')),
              ]),
            ),
          ),
        if (mins > 0) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text('Focused ${fmtMinutes(mins)}')),
        if (tasks.isEmpty) const Text('No tasks.') else for (final t in tasks) TaskTile(t),
        const SizedBox(height: 80),
      ]),
    );
  }

  Widget _cell(AppController c, int day, int daysInMonth, Map<String, String> examDays) {
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 52);
    final d = DateTime(month.year, month.month, day);
    final k = dayKey(d);
    final sel = d == selected;
    final hasTasks = c.tasksOn(d).isNotEmpty;
    final focused = c.minutesOn(d) > 0;
    final exam = examDays.containsKey(k);
    final scheme = Theme.of(context).colorScheme;
    final isToday = d == dateOnly(DateTime.now());
    return Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => selected = d),
        child: Container(
          height: 48,
          decoration: BoxDecoration(
            color: sel ? scheme.primary : null,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: isToday && !sel ? scheme.primary : Colors.transparent),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text('$day', style: TextStyle(fontWeight: FontWeight.w600, color: sel ? Colors.white : null)),
            const SizedBox(height: 3),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              if (hasTasks) _dot(sel ? Colors.white : AppColors.primary),
              if (focused) _dot(sel ? Colors.white : AppColors.success),
              if (exam) _dot(sel ? Colors.white : AppColors.danger),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _dot(Color c) => Container(
        width: 5,
        height: 5,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(text, style: const TextStyle(fontSize: 12)),
      ]);
}
