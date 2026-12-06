import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../settings/backup.dart';

/// Splash + onboarding + user mode selection + first profile creation.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  int step = 0;
  UserMode? mode;
  final name = TextEditingController();
  final grade = TextEditingController();
  bool starter = true;
  bool busy = false;

  static const _icons = {
    UserMode.primary: Icons.child_care_rounded,
    UserMode.middle: Icons.backpack_rounded,
    UserMode.career: Icons.school_rounded,
    UserMode.work: Icons.work_rounded,
  };

  Future<void> _finish() async {
    final m = mode;
    if (m == null) return;
    if (m.isChild) {
      final ok = await requireParentPin(context, ref);
      if (!ok) return;
    }
    setState(() => busy = true);
    await ref.read(appControllerProvider).createProfile(
          name: name.text,
          mode: m,
          grade: grade.text.trim(),
          starterPlan: starter,
        );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              child: switch (step) {
                0 => _welcome(),
                1 => _modes(),
                _ => _details(),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _welcome() {
    return Padding(
      key: const ValueKey(0),
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          const Spacer(),
          Container(
            width: 120,
            height: 120,
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.primary, AppColors.blue]),
              borderRadius: BorderRadius.circular(34),
            ),
            child: const Icon(Icons.lock_clock_rounded, color: Colors.white, size: 64),
          ),
          const SizedBox(height: 28),
          const Text('FocusLock', style: TextStyle(fontSize: 38, fontWeight: FontWeight.w800, color: AppColors.primary)),
          const SizedBox(height: 6),
          const Text('Focus. Learn. Achieve.', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 28),
          for (final f in const [
            (Icons.block_rounded, 'Block Instagram, Facebook, YouTube & Reels while you study'),
            (Icons.timer_rounded, 'Focus timer with strict mode and breaks'),
            (Icons.route_rounded, 'Study roadmaps, planner, homework & exam countdown'),
            (Icons.family_restroom_rounded, 'Parent controls with PIN for kids'),
            (Icons.wifi_off_rounded, 'Works offline. Your data stays on your phone'),
          ])
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(children: [
                Icon(f.$1, color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(child: Text(f.$2, style: const TextStyle(fontSize: 15))),
              ]),
            ),
          const Spacer(),
          SizedBox(
            width: double.infinity,
            child: FilledButton(onPressed: () => setState(() => step = 1), child: const Text('Get started')),
          ),
          const SizedBox(height: 8),
          TextButton.icon(
            onPressed: () => pickAndRestore(context, ref),
            icon: const Icon(Icons.restore_rounded),
            label: const Text('New phone? Restore from backup'),
          ),
        ],
      ),
    );
  }

  Widget _modes() {
    return ListView(
      key: const ValueKey(1),
      padding: const EdgeInsets.all(24),
      children: [
        Row(children: [
          IconButton(onPressed: () => setState(() => step = 0), icon: const Icon(Icons.arrow_back)),
          const SizedBox(width: 4),
          const Expanded(child: Text('Who is using FocusLock?', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 6),
        const Text('Each mode has its own dashboard. You can add more profiles later.'),
        const SizedBox(height: 18),
        for (final m in UserMode.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: AppCard(
              onTap: () => setState(() {
                mode = m;
                step = 2;
              }),
              child: Row(children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: AppColors.modeGradient(m)),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(_icons[m], color: Colors.white, size: 30),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.label, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(m.subtitle, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ]),
                ),
                const Icon(Icons.chevron_right_rounded),
              ]),
            ),
          ),
      ],
    );
  }

  Widget _details() {
    final m = mode!;
    final kid = m.isChild;
    return ListView(
      key: const ValueKey(2),
      padding: const EdgeInsets.all(24),
      children: [
        Row(children: [
          IconButton(onPressed: () => setState(() => step = 1), icon: const Icon(Icons.arrow_back)),
          Expanded(child: Text(m.label, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800))),
        ]),
        const SizedBox(height: 16),
        Text(kid ? "Child's first name" : 'Your name', style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(hintText: 'Name')),
        const SizedBox(height: 16),
        Text(switch (m) {
          UserMode.primary || UserMode.middle => 'Class / grade',
          UserMode.career => 'Class, course or target (optional)',
          UserMode.work => 'Role (optional)',
        }, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextField(
          controller: grade,
          decoration: InputDecoration(hintText: switch (m) {
            UserMode.primary => 'e.g. Class 3',
            UserMode.middle => 'e.g. Grade 7',
            UserMode.career => 'e.g. Class 12, B.Tech, job seeker',
            UserMode.work => 'e.g. Technical Lead',
          }),
        ),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: starter,
          onChanged: (v) => setState(() => starter = v),
          title: const Text('Add a starter plan'),
          subtitle: Text(switch (m) {
            UserMode.career => 'Example roadmap: .NET Architect interview (C#, ASP.NET Core, Azure, Microservices, Coding)',
            UserMode.work => 'A weekday deep-work blocking schedule',
            _ => 'Basic subjects, a study-time schedule and two rewards',
          }),
        ),
        if (kid)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: AppCard(
              child: Row(children: [
                Icon(Icons.shield_rounded, color: AppColors.primary),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                      'Next, a parent creates a PIN. The child cannot change blocked apps, schedules or stop a session without it. '
                      "Child data is stored only on this device."),
                ),
              ]),
            ),
          ),
        const SizedBox(height: 24),
        FilledButton(onPressed: busy ? null : _finish, child: Text(kid ? 'Continue to parent PIN' : 'Start')),
      ],
    );
  }
}
