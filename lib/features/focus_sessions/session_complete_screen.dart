import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import 'focus_setup_sheet.dart';

class SessionCompleteScreen extends ConsumerWidget {
  const SessionCompleteScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final s = c.lastFinished;
    final p = c.profile;
    final done = s?.completed ?? true;
    final earned = s == null ? 0 : s.minutes ~/ 5 + (s.completed ? 5 : 0);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 24),
                Icon(done ? Icons.emoji_events_rounded : Icons.hourglass_bottom_rounded,
                    size: 120, color: done ? AppColors.star : AppColors.warning),
                const SizedBox(height: 12),
                Text(done ? 'Great Job!' : 'Session ended early',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                Text(
                  s == null
                      ? ''
                      : done
                          ? 'You completed a focus session of ${fmtMinutes(s.plannedMinutes)}!'
                          : 'You focused for ${fmtMinutes(s.minutes)} of ${fmtMinutes(s.plannedMinutes)}. Try a shorter session next time.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, height: 1.4),
                ),
                const SizedBox(height: 24),
                TwoUp(
                  StatTile(icon: Icons.timer_rounded, color: AppColors.primary, value: fmtMinutes(c.todayMinutes), label: 'Focus today'),
                  StatTile(icon: Icons.local_fire_department_rounded, color: AppColors.warning, value: '${c.streak} days', label: 'Streak'),
                ),
                const SizedBox(height: 12),
                StatTile(
                  icon: Icons.star_rounded,
                  color: AppColors.star,
                  value: '+$earned',
                  label: p?.isChild == true ? 'Stars earned (total ${p?.points ?? 0})' : 'Focus points (total ${p?.points ?? 0})',
                ),
                const SizedBox(height: 28),
                FilledButton(
                  onPressed: () => showFocusSetup(context, ref),
                  child: const Text('Keep going'),
                ),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => context.go('/home'), child: const Text('Back to home')),
                TextButton(onPressed: () => context.go('/stats'), child: const Text('View details →')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
