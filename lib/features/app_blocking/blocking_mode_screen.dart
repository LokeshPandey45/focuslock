import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/platform/capabilities.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Choose the blocking engine: Strongest (Accessibility) or Bank-safe (Usage Access + overlay).
class BlockingModeScreen extends ConsumerStatefulWidget {
  const BlockingModeScreen({super.key});
  @override
  ConsumerState<BlockingModeScreen> createState() => _BlockingModeScreenState();
}

class _BlockingModeScreenState extends ConsumerState<BlockingModeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    ref.read(appControllerProvider).refreshPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.read(appControllerProvider).refreshPermission();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final h = c.health;
    if (!PlatformCapabilities.current.appBlocking) {
      return Scaffold(
        appBar: AppBar(title: const Text('Blocking mode')),
        body: PageBody(children: [Text(PlatformCapabilities.current.blockingNote)]),
      );
    }
    final bank = c.bankSafe;
    return Scaffold(
      appBar: AppBar(title: const Text('Blocking mode')),
      body: PageBody(children: [
        _modeCard(
          context,
          selected: !bank,
          icon: Icons.shield_rounded,
          title: 'Strongest',
          subtitle: 'Uses Accessibility. Blocks apps, Reels/Shorts only, websites in browsers, and protects FocusLock\'s own settings.',
          note: 'Some banking apps (e.g. ICICI iMobile, some UPI apps) refuse to open while an Accessibility app is on.',
          onTap: () => c.setBlockEngine('accessibility'),
        ),
        const SizedBox(height: 10),
        _modeCard(
          context,
          selected: bank,
          icon: Icons.account_balance_rounded,
          title: 'Bank-safe',
          subtitle: 'Uses Usage access + "Display over other apps". Blocks apps, schedules, kids lock, free time and phone Settings lock.',
          note: 'Banking apps work. Not available here: Reels-only blocking and website blocking inside browsers.',
          onTap: () => c.setBlockEngine('usage'),
        ),
        SectionHeader(bank ? 'Bank-safe setup' : 'Strongest setup'),
        if (bank) ...[
          _step(context, 1, 'Allow Usage access', 'Settings › Usage access › FocusLock › Allow.', h.usageAccess, c.blocker.openUsageAccess),
          _step(context, 2, 'Allow "Display over other apps"', 'Lets FocusLock show the block screen over a blocked app.', h.overlay,
              c.blocker.openOverlay),
          _step(
            context,
            3,
            'Turn OFF FocusLock in Accessibility',
            'So banking apps stop complaining. Accessibility › Downloaded apps › FocusLock App Blocker › Off.',
            !h.enabled,
            c.blocker.openPermissionSettings,
          ),
          _step(context, 4, 'Keep FocusLock running', 'Battery no restrictions + autostart, so the guard keeps watching.',
              h.batteryUnrestricted, c.blocker.requestIgnoreBattery),
        ] else ...[
          _step(context, 1, 'Turn ON FocusLock App Blocker', 'Accessibility › Downloaded apps › FocusLock App Blocker › On.',
              h.enabled && h.running, c.blocker.openPermissionSettings),
          _step(context, 2, 'Keep FocusLock running', 'Battery no restrictions + autostart.', h.batteryUnrestricted,
              c.blocker.requestIgnoreBattery),
        ],
        const SizedBox(height: 8),
        Text(
          bank
              ? (h.bankSafeReady ? 'Bank-safe mode is active.' : 'Finish steps 1 and 2 to start blocking.')
              : (h.enabled && h.running ? 'Strongest mode is active.' : 'Turn on the blocker to start blocking.'),
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: (bank ? h.bankSafeReady : h.enabled && h.running) ? AppColors.success : AppColors.warning,
          ),
        ),
      ]),
    );
  }

  Widget _modeCard(BuildContext context,
      {required bool selected,
      required IconData icon,
      required String title,
      required String subtitle,
      required String note,
      required VoidCallback onTap}) {
    final primary = Theme.of(context).colorScheme.primary;
    return AppCard(
      onTap: onTap,
      color: selected ? primary.withValues(alpha: 0.08) : null,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, color: primary, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(subtitle, style: const TextStyle(height: 1.35)),
            const SizedBox(height: 6),
            Text(note, style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.35)),
          ]),
        ),
        Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: primary),
      ]),
    );
  }

  Widget _step(BuildContext context, int n, String title, String detail, bool ok, Future<void> Function() open) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: ok ? AppColors.success : Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
            child: ok
                ? const Icon(Icons.check, size: 16, color: Colors.white)
                : Text('$n', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(detail, style: const TextStyle(fontSize: 13, height: 1.35)),
            ]),
          ),
          if (!ok) TextButton(onPressed: open, child: const Text('Open')),
        ]),
      ),
    );
  }
}
