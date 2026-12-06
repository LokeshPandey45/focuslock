import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/focus_sounds.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import 'sound_picker.dart';

/// Bottom sheet to configure and start a focus session.
Future<void> showFocusSetup(BuildContext context, WidgetRef ref, {String? subjectId, String? label, int? minutes}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _FocusSetup(subjectId: subjectId, label: label, minutes: minutes),
  );
}

class _FocusSetup extends ConsumerStatefulWidget {
  const _FocusSetup({this.subjectId, this.label, this.minutes});
  final String? subjectId;
  final String? label;
  final int? minutes;
  @override
  ConsumerState<_FocusSetup> createState() => _FocusSetupState();
}

class _FocusSetupState extends ConsumerState<_FocusSetup> {
  late int minutes;
  late SessionType type;
  String? subjectId;
  late final TextEditingController label;
  late FocusSound sound;

  @override
  void initState() {
    super.initState();
    final c = ref.read(appControllerProvider);
    final p = c.profile!;
    minutes = widget.minutes ?? p.defaultMinutes;
    subjectId = widget.subjectId;
    label = TextEditingController(text: widget.label ?? '');
    sound = FocusSound.parse(p.focusSound);
    type = switch (p.mode) {
      UserMode.primary || UserMode.middle => SessionType.homework,
      UserMode.career => SessionType.study,
      UserMode.work => SessionType.deepWork,
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile!;
    final presets = p.isChild ? [10, 15, 20, 25, 30] : [15, 25, 30, 45, 60, 90];
    final types = p.isChild
        ? [SessionType.homework, SessionType.reading, SessionType.study]
        : SessionType.values.where((t) => t != SessionType.homework).toList();
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Start a focus session', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            const Text('Duration', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final m in presets)
                ChoiceChip(label: Text('$m min'), selected: minutes == m, onSelected: (_) => setState(() => minutes = m)),
              ActionChip(
                avatar: const Icon(Icons.edit, size: 16),
                label: Text(presets.contains(minutes) ? 'Custom' : '$minutes min'),
                onPressed: () async {
                  final v = await askText(context, 'Custom minutes', hint: '1 - 240', number: true);
                  final n = int.tryParse(v ?? '');
                  if (n != null && n > 0 && n <= 240) setState(() => minutes = n);
                },
              ),
            ]),
            const SizedBox(height: 16),
            const Text('Session type', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final t in types)
                ChoiceChip(label: Text(t.label), selected: type == t, onSelected: (_) => setState(() => type = t)),
            ]),
            if (c.mySubjects.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: subjectId,
                decoration: const InputDecoration(labelText: 'Subject (optional)'),
                items: [
                  const DropdownMenuItem<String?>(value: null, child: Text('None')),
                  for (final s in c.mySubjects) DropdownMenuItem<String?>(value: s.id, child: Text(s.name)),
                ],
                onChanged: (v) => setState(() => subjectId = v),
              ),
            ],
            const SizedBox(height: 12),
            TextField(controller: label, decoration: const InputDecoration(labelText: 'Session goal (optional)')),
            const SizedBox(height: 12),
            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              onTap: () async {
                final picked = await showSoundPicker(context, ref, sound);
                if (picked != null && mounted) setState(() => sound = picked);
              },
              child: Row(children: [
                Icon(soundIcon(sound), color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Focus sound', style: TextStyle(fontSize: 12)),
                    Text(sound.label + (sound.needsHeadphones ? '  ·  use headphones' : ''),
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded),
              ]),
            ),
            const SizedBox(height: 12),
            Row(children: [
              Icon(Icons.block_rounded, size: 18, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  c.blocker.isSupported
                      ? '${p.blockedApps.length} apps will be blocked${p.effectiveStrict ? ' · strict mode ON' : ''}'
                      : 'Timer only on this device (app blocking works in the Android app)',
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
            ]),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Start $minutes min'),
                onPressed: () async {
                  Navigator.pop(context);
                  if (sound.name != p.focusSound) {
                    await c.updateProfile((x) => x.focusSound = sound.name);
                  }
                  await c.startSession(
                    minutes: minutes,
                    type: type,
                    subjectId: subjectId,
                    label: label.text.trim().isEmpty ? null : label.text.trim(),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
