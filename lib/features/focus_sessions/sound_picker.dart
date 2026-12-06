import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/focus_sounds.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

IconData soundIcon(FocusSound s) => switch (s) {
      FocusSound.none => Icons.volume_off_rounded,
      FocusSound.lofi || FocusSound.piano || FocusSound.flute => Icons.music_note_rounded,
      FocusSound.om || FocusSound.omAlpha => Icons.self_improvement_rounded,
      FocusSound.rain => Icons.water_drop_rounded,
      FocusSound.brown || FocusSound.pink => Icons.graphic_eq_rounded,
      _ => Icons.headphones_rounded,
    };

/// List of sounds with a preview button. Returns the picked sound (or null if dismissed).
/// [keepPlaying]: when true (during a focus session) the picked sound keeps playing afterwards.
Future<FocusSound?> showSoundPicker(BuildContext context, WidgetRef ref, FocusSound selected, {bool keepPlaying = false}) async {
  final player = FocusSoundPlayer.instance;
  final before = player.current;
  final wasPlaying = player.playing;
  final child = ref.read(appControllerProvider).profile?.isChild ?? false;
  final picked = await showModalBottomSheet<FocusSound>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _SoundList(selected: selected, child: child),
  );
  if (keepPlaying) {
    final s = picked ?? (wasPlaying ? before : FocusSound.none);
    if (s == FocusSound.none) {
      await player.stop();
    } else {
      await player.play(s);
    }
  } else {
    await player.stop();
  }
  return picked;
}

class _SoundList extends StatelessWidget {
  const _SoundList({required this.selected, required this.child});
  final FocusSound selected;
  final bool child;

  @override
  Widget build(BuildContext context) {
    final player = FocusSoundPlayer.instance;
    return ListenableBuilder(
      listenable: player,
      builder: (context, _) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: [
            const Text('Focus sound', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              child
                  ? 'Calm sounds while studying. Tap play to listen.'
                  : 'Binaural beats work only with headphones. Tap play to listen first. '
                      'Research on binaural beats is mixed – use what helps you.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 13),
            ),
            const SizedBox(height: 12),
            for (final s in FocusSound.forChild(child))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  color: s == selected ? Theme.of(context).colorScheme.primary.withValues(alpha: 0.08) : null,
                  onTap: () => Navigator.pop(context, s),
                  child: Row(children: [
                    Icon(soundIcon(s), color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Flexible(child: Text(s.label, style: const TextStyle(fontWeight: FontWeight.w700))),
                          if (s.needsHeadphones) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.headset_rounded, size: 14),
                          ],
                        ]),
                        Text(s.description, style: const TextStyle(fontSize: 12)),
                      ]),
                    ),
                    if (s != FocusSound.none)
                      IconButton(
                        tooltip: 'Preview',
                        icon: Icon(player.playing && player.current == s ? Icons.stop_circle_rounded : Icons.play_circle_rounded),
                        onPressed: () => player.toggle(s),
                      ),
                    Icon(s == selected ? Icons.radio_button_checked : Icons.radio_button_off,
                        color: Theme.of(context).colorScheme.primary),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Settings › Focus sounds: default sound + volume + previews.
class SoundsScreen extends ConsumerWidget {
  const SoundsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile;
    if (p == null) return const SizedBox.shrink();
    final player = FocusSoundPlayer.instance;
    final selected = FocusSound.parse(p.focusSound);
    return PopScope(
      onPopInvokedWithResult: (_, __) => player.stop(),
      child: Scaffold(
        appBar: AppBar(title: const Text('Focus sounds')),
        body: ListenableBuilder(
          listenable: player,
          builder: (context, _) => PageBody(children: [
            Text(
              'The sound you choose plays during focus sessions and stops on breaks and when the session ends. '
              'All sounds are built into the app and work offline.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
            AppCard(
              child: Row(children: [
                const Icon(Icons.volume_down_rounded),
                Expanded(
                  child: Slider(
                    value: p.soundVolume.clamp(0.0, 1.0).toDouble(),
                    onChanged: (v) {
                      player.setVolume(v);
                      c.updateProfile((x) => x.soundVolume = v);
                    },
                  ),
                ),
                const Icon(Icons.volume_up_rounded),
              ]),
            ),
            const SectionHeader('Sounds'),
            for (final s in FocusSound.forChild(p.isChild))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  onTap: () async {
                    if (p.isChild && !await requireParentPin(context, ref)) return;
                    await c.updateProfile((x) => x.focusSound = s.name);
                    if (context.mounted) toast(context, s == FocusSound.none ? 'Sessions will be silent' : '${s.label} set as focus sound');
                  },
                  child: Row(children: [
                    Icon(soundIcon(s), color: Theme.of(context).colorScheme.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(s.label + (s.needsHeadphones ? '  ·  headphones' : ''),
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        Text(s.description, style: const TextStyle(fontSize: 12)),
                      ]),
                    ),
                    if (s != FocusSound.none)
                      IconButton(
                        icon: Icon(player.playing && player.current == s ? Icons.stop_circle_rounded : Icons.play_circle_rounded),
                        onPressed: () => (player.playing && player.current == s) ? player.stop() : player.play(s, vol: p.soundVolume),
                      ),
                    Icon(s == selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                        color: Theme.of(context).colorScheme.primary),
                  ]),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
