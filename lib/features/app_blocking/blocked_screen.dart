import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../motivation/thoughts.dart';

/// Shown when the user opens a blocked app (opened by the native blocker).
class BlockedScreen extends ConsumerWidget {
  const BlockedScreen({super.key, required this.package});
  final String package;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile;
    final a = c.active;
    final name = c.appName(package);
    final schedule = c.activeSchedule;
    final now = DateTime.now();
    final tried = (c.blockStats[dayKey(now)] ?? const {})[package] ?? 0;
    String until = '';
    if (a != null) {
      final r = a.remainingSeconds(now);
      until = '${(r ~/ 60).toString().padLeft(2, '0')}:${(r % 60).toString().padLeft(2, '0')} left in your session';
    } else if (schedule != null) {
      until = '"${schedule.name}" until ${fmtMinOfDay(schedule.endMin)}';
    } else if (p?.alwaysBlock == true) {
      until = (p?.isChild ?? false) ? 'Ask a parent for free time' : 'Always blocked';
    }
    final kid = p?.isChild ?? false;
    return Scaffold(
      backgroundColor: const Color(0xFF0E1430),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const Spacer(),
                  AppIconView(package, size: 72),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: AppColors.danger.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(20)),
                    child: Text('$name is blocked', style: const TextStyle(color: Color(0xFFFF8A8E), fontWeight: FontWeight.w600)),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    kid ? 'Study time first!' : 'Ruk jao. Your goal is waiting.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800, height: 1.2),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    kid
                        ? 'You can play after you finish. Every finished session gives you stars!'
                        : 'Reels will still be there later. This focus time won\'t come back.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 16, height: 1.4),
                  ),
                  const SizedBox(height: 20),
                  Builder(builder: (_) {
                    final pool = thoughtsFor(p?.mode ?? UserMode.career);
                    final th = pool[(now.minute + tried) % pool.length];
                    return Text('"${c.helpHinglish ? th.hi : th.en}"${th.by != null ? '\n— ${th.by}' : ''}',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14, fontStyle: FontStyle.italic, height: 1.4));
                  }),
                  const SizedBox(height: 20),
                  if (until.isNotEmpty)
                    Text(until, style: const TextStyle(color: Color(0xFF6FD3FF), fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  if (tried > 0)
                    Text('Opened $tried× today', style: TextStyle(color: Colors.white.withValues(alpha: 0.6))),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => context.go(a != null ? '/focus' : '/home'),
                      child: Text(a != null ? 'Back to focus' : 'Back to FocusLock'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: () => SystemNavigator.pop(),
                    child: Text('Close', style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
