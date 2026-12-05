import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../focus_sessions/focus_setup_sheet.dart';

/// Subject with its chapters / topics: estimates, target dates, revision dates, completion.
class SubjectDetailScreen extends ConsumerWidget {
  const SubjectDetailScreen({super.key, required this.subjectId});
  final String subjectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final s = c.subjectById(subjectId);
    if (s == null) return const Scaffold(body: Center(child: Text('Subject not found')));
    final kid = c.profile?.isChild ?? false;
    final totalEst = s.topics.where((t) => !t.done).fold<int>(0, (a, t) => a + t.estMinutes);
    return Scaffold(
      appBar: AppBar(
        title: Text(s.name),
        actions: [
          PopupMenuButton<String>(
            onSelected: (v) async {
              if (v == 'rename') {
                final t = await askText(context, 'Subject name', initial: s.name);
                if (t != null && t.trim().isNotEmpty) {
                  s.name = t.trim();
                  await c.saveSubject(s);
                }
              } else if (v == 'minutes') {
                final t = await askText(context, 'Daily minutes', initial: '${s.dailyMinutes}', number: true);
                final n = int.tryParse(t ?? '');
                if (n != null && n > 0) {
                  s.dailyMinutes = n;
                  await c.saveSubject(s);
                }
              } else if (v == 'color') {
                s.color = subjectColors[(subjectColors.indexOf(s.color) + 1) % subjectColors.length];
                await c.saveSubject(s);
              } else if (v == 'delete') {
                if (await confirm(context, 'Delete ${s.name}?', 'All its topics will be deleted.', ok: 'Delete')) {
                  await c.deleteSubject(s.id);
                  if (context.mounted) context.pop();
                }
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'rename', child: Text('Rename')),
              PopupMenuItem(value: 'minutes', child: Text('Daily minutes')),
              PopupMenuItem(value: 'color', child: Text('Change colour')),
              PopupMenuItem(value: 'delete', child: Text('Delete subject')),
            ],
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _addTopic(context, c, s, kid),
        icon: const Icon(Icons.add),
        label: Text(kid ? 'Chapter' : 'Topic'),
      ),
      body: PageBody(children: [
        AppCard(
          child: Row(children: [
            RingProgress(
              value: s.progress,
              size: 70,
              color: Color(s.color),
              child: Text('${(s.progress * 100).round()}%', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${s.doneCount} of ${s.topics.length} ${kid ? 'chapters' : 'topics'} done',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 4),
                Text('${fmtMinutes(totalEst)} estimated remaining · ${s.dailyMinutes} min/day'),
              ]),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          icon: const Icon(Icons.play_arrow_rounded),
          label: Text('Focus on ${s.name}'),
          onPressed: () => showFocusSetup(context, ref, subjectId: s.id, minutes: s.dailyMinutes),
        ),
        SectionHeader(kid ? 'Chapters' : 'Topics & chapters'),
        if (s.topics.isEmpty)
          EmptyState(
            icon: Icons.list_alt_rounded,
            title: 'No ${kid ? 'chapters' : 'topics'} yet',
            message: 'Add chapters/topics with an estimated time. The smart planner will schedule them for you.',
          ),
        for (final t in s.topics) _TopicTile(c: c, s: s, t: t),
        const SizedBox(height: 80),
      ]),
    );
  }

  Future<void> _addTopic(BuildContext context, AppController c, Subject s, bool kid) async {
    final name = await askText(context, kid ? 'Chapter name' : 'Topic name');
    if (name == null || name.trim().isEmpty || !context.mounted) return;
    final est = await askText(context, 'Estimated minutes', initial: '${s.dailyMinutes}', number: true);
    await c.addTopic(s.id, name, estMinutes: int.tryParse(est ?? '') ?? s.dailyMinutes);
  }
}

class _TopicTile extends StatelessWidget {
  const _TopicTile({required this.c, required this.s, required this.t});
  final AppController c;
  final Subject s;
  final Topic t;

  @override
  Widget build(BuildContext context) {
    final rev = parseDay(t.revisionDate);
    final revDue = t.done && rev != null && !rev.isAfter(DateTime.now());
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(children: [
          Checkbox(value: t.done, activeColor: Color(s.color), onChanged: (_) => c.toggleTopic(s.id, t.id)),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(t.name,
                  style: TextStyle(fontWeight: FontWeight.w600, decoration: t.done ? TextDecoration.lineThrough : null)),
              Text(
                [
                  fmtMinutes(t.estMinutes),
                  if (t.targetDate != null) 'target ${t.targetDate}',
                  if (t.done && t.revisionDate != null) 'revise ${t.revisionDate}',
                ].join(' · '),
                style: TextStyle(fontSize: 12, color: revDue ? AppColors.warning : Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
          PopupMenuButton<String>(
            onSelected: (v) async {
              final now = DateTime.now();
              if (v == 'target' || v == 'revision') {
                final d = await showDatePicker(
                  context: context,
                  firstDate: now.subtract(const Duration(days: 30)),
                  lastDate: now.add(const Duration(days: 1095)),
                  initialDate: now,
                );
                if (d == null) return;
                if (v == 'target') {
                  t.targetDate = dayKey(d);
                } else {
                  t.revisionDate = dayKey(d);
                }
                await c.saveSubject(s);
              } else if (v == 'est') {
                final x = await askText(context, 'Estimated minutes', initial: '${t.estMinutes}', number: true);
                final n = int.tryParse(x ?? '');
                if (n != null && n > 0) {
                  t.estMinutes = n;
                  await c.saveSubject(s);
                }
              } else if (v == 'plan') {
                await c.addTask(
                  title: '${s.name} – ${t.name}',
                  date: now,
                  minutes: t.estMinutes,
                  subjectId: s.id,
                  topicId: t.id,
                  kind: t.done ? TaskKind.revision : (c.profile?.isChild == true ? TaskKind.homework : TaskKind.study),
                );
                if (context.mounted) toast(context, 'Added to today\'s plan');
              } else if (v == 'delete') {
                await c.deleteTopic(s.id, t.id);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'plan', child: Text('Add to today')),
              PopupMenuItem(value: 'est', child: Text('Estimated time')),
              PopupMenuItem(value: 'target', child: Text('Set target date')),
              PopupMenuItem(value: 'revision', child: Text('Schedule revision')),
              PopupMenuItem(value: 'delete', child: Text('Delete')),
            ],
          ),
        ]),
      ),
    );
  }
}
