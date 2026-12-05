import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import 'task_tile.dart';

/// Homework tracker with due dates (school modes, usable by anyone).
class HomeworkScreen extends ConsumerWidget {
  const HomeworkScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final all = c.homework;
    final pending = all.where((t) => !t.done).toList();
    final done = all.where((t) => t.done).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Homework tracker')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showAddTask(context, ref, kind: TaskKind.homework),
        icon: const Icon(Icons.add),
        label: const Text('Homework'),
      ),
      body: PageBody(children: [
        if (all.isNotEmpty) ...[
          ThinProgress(done.length / all.length),
          const SizedBox(height: 6),
          Text('${done.length} of ${all.length} done', style: const TextStyle(fontSize: 12)),
        ],
        SectionHeader('Pending (${pending.length})'),
        if (pending.isEmpty)
          const EmptyState(icon: Icons.celebration_rounded, title: 'All homework done!', message: 'Add new homework with its due date.')
        else
          for (final t in pending) TaskTile(t, showDate: true, big: c.mode == UserMode.primary),
        if (done.isNotEmpty) ...[
          SectionHeader('Done (${done.length})'),
          for (final t in done.take(20)) TaskTile(t, showDate: true),
        ],
        const SizedBox(height: 80),
      ]),
    );
  }
}
