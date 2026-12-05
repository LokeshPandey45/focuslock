import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Automatic blocking schedules (different days and times, overnight supported).
class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  Future<bool> _guard(BuildContext context, WidgetRef ref) async {
    final c = ref.read(appControllerProvider);
    if (c.profile?.isChild == true) return requireParentPin(context, ref);
    return true;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final list = c.mySchedules;
    return Scaffold(
      appBar: AppBar(title: const Text('Schedule focus')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          if (await _guard(context, ref) && context.mounted) await editSchedule(context, ref, null);
        },
        icon: const Icon(Icons.add),
        label: const Text('Add schedule'),
      ),
      body: PageBody(children: [
        Text('Selected apps are blocked automatically at these times — even if you forget to start a session. '
            'Enforced on each device by its own blocker.',
            style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        const SizedBox(height: 14),
        if (list.isEmpty)
          const EmptyState(icon: Icons.schedule_rounded, title: 'No schedules', message: 'Add study, office or bedtime schedules.'),
        for (final s in list)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              onTap: () async {
                if (await _guard(context, ref) && context.mounted) await editSchedule(context, ref, s);
              },
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(Icons.lock_clock_rounded, color: s.isActiveAt(DateTime.now()) ? AppColors.success : AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(s.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      Text('${fmtMinOfDay(s.startMin)} – ${fmtMinOfDay(s.endMin)}'
                          '${s.isActiveAt(DateTime.now()) ? ' · active now' : ''}'),
                    ]),
                  ),
                  Switch(
                    value: s.enabled,
                    onChanged: (v) async {
                      if (!await _guard(context, ref)) return;
                      s.enabled = v;
                      await c.saveSchedule(s);
                    },
                  ),
                ]),
                const SizedBox(height: 10),
                Row(children: [
                  for (var d = 1; d <= 7; d++)
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 5),
                        decoration: BoxDecoration(
                          color: s.days.contains(d) ? AppColors.primary.withValues(alpha: 0.15) : null,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(weekdayShort[d - 1],
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: s.days.contains(d) ? AppColors.primary : Theme.of(context).colorScheme.onSurfaceVariant)),
                      ),
                    ),
                ]),
              ]),
            ),
          ),
        const SizedBox(height: 80),
      ]),
    );
  }
}

Future<void> editSchedule(BuildContext context, WidgetRef ref, BlockSchedule? existing) async {
  final c = ref.read(appControllerProvider);
  final name = TextEditingController(text: existing?.name ?? 'Study time');
  final days = Set<int>.of(existing?.days ?? [1, 2, 3, 4, 5]);
  var start = existing?.startMin ?? 9 * 60;
  var end = existing?.endMin ?? 11 * 60;

  Future<int?> pick(BuildContext ctx, int m) async {
    final t = await showTimePicker(context: ctx, initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60));
    return t == null ? null : t.hour * 60 + t.minute;
  }

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(ctx).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(existing == null ? 'New schedule' : 'Edit schedule', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
          const SizedBox(height: 12),
          Wrap(spacing: 6, children: [
            for (var d = 1; d <= 7; d++)
              FilterChip(
                label: Text(weekdayNames[d - 1]),
                selected: days.contains(d),
                onSelected: (v) => setState(() => v ? days.add(d) : days.remove(d)),
              ),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final v = await pick(ctx, start);
                  if (v != null) setState(() => start = v);
                },
                child: Text('From ${fmtMinOfDay(start)}'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
                  final v = await pick(ctx, end);
                  if (v != null) setState(() => end = v);
                },
                child: Text('To ${fmtMinOfDay(end)}'),
              ),
            ),
          ]),
          if (end < start)
            const Padding(padding: EdgeInsets.only(top: 6), child: Text('Overnight schedule (ends next day)', style: TextStyle(fontSize: 12))),
          const SizedBox(height: 16),
          Row(children: [
            if (existing != null)
              TextButton(
                onPressed: () async {
                  await c.deleteSchedule(existing.id);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: const Text('Delete', style: TextStyle(color: AppColors.danger)),
              ),
            const Spacer(),
            FilledButton(
              onPressed: () async {
                if (days.isEmpty || start == end) return;
                final list = days.toList()..sort();
                if (existing == null) {
                  await c.addSchedule(BlockSchedule(
                    id: newId(),
                    profileId: c.activeProfileId ?? '',
                    name: name.text.trim().isEmpty ? 'Schedule' : name.text.trim(),
                    days: list,
                    startMin: start,
                    endMin: end,
                  ));
                } else {
                  existing
                    ..name = name.text.trim().isEmpty ? existing.name : name.text.trim()
                    ..days = list
                    ..startMin = start
                    ..endMin = end;
                  await c.saveSchedule(existing);
                }
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ]),
        ]),
      ),
    ),
  );
}
