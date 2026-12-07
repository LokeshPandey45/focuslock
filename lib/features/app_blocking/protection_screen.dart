import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/capabilities.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import 'permission_banner.dart';

/// "Keep FocusLock running": everything that stops phones from killing the blocker.
class ProtectionScreen extends ConsumerStatefulWidget {
  const ProtectionScreen({super.key});
  @override
  ConsumerState<ProtectionScreen> createState() => _ProtectionScreenState();
}

class _ProtectionScreenState extends ConsumerState<ProtectionScreen> with WidgetsBindingObserver {
  bool autostartDone = false;
  bool recentsDone = false;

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

  String _recentsHowTo(String brand) {
    if (brand.contains('xiaomi') || brand.contains('redmi') || brand.contains('poco')) {
      return 'Open recent apps, long-press FocusLock (or swipe it down) and tap the lock icon.';
    }
    if (brand.contains('oppo') || brand.contains('realme') || brand.contains('oneplus')) {
      return 'Open recent apps, tap the ⋮ / menu on FocusLock and choose "Lock".';
    }
    if (brand.contains('vivo') || brand.contains('iqoo')) {
      return 'Open recent apps, swipe FocusLock down (or long-press) and tap "Lock".';
    }
    if (brand.contains('samsung')) {
      return 'Open recent apps, tap the FocusLock icon on top and choose "Keep open".';
    }
    return 'Open recent apps and lock / pin FocusLock if your phone offers it, so "Clear all" skips it.';
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final h = c.health;
    final caps = PlatformCapabilities.current;
    if (!caps.appBlocking) {
      return Scaffold(
        appBar: AppBar(title: const Text('Keep FocusLock running')),
        body: PageBody(children: [Text(caps.blockingNote)]),
      );
    }
    final brand = h.manufacturer.isEmpty ? 'your phone' : h.manufacturer[0].toUpperCase() + h.manufacturer.substring(1);
    final steps = <_Step>[
      if (c.bankSafe)
        _Step(
          'Bank-safe mode permissions',
          'Usage access and "Display over other apps" must be allowed.',
          h.bankSafeReady,
          h.bankSafeReady ? null : ('Fix', () async {
            context.push('/blocking-mode');
          }),
        )
      else
      _Step(
        'App blocker ON and running',
        h.killed
            ? 'Your phone stopped the blocker. Open Accessibility, turn FocusLock App Blocker OFF and ON again.'
            : 'FocusLock App Blocker must be ON in Accessibility.',
        h.enabled && h.running,
        h.enabled && h.running ? null : ('Fix', () => showPermissionGuide(context, ref)),
      ),
      _Step(
        'Battery: no restrictions',
        'Lets FocusLock run in the background. Choose "Allow" / "No restrictions".',
        h.batteryUnrestricted,
        h.batteryUnrestricted ? null : ('Allow', c.blocker.requestIgnoreBattery),
      ),
      _Step(
        'Autostart / background launch',
        'On $brand turn ON Autostart (or "Allow background activity") for FocusLock.',
        autostartDone,
        ('Open', () async {
          await c.blocker.openAutostart();
          setState(() => autostartDone = true);
        }),
      ),
      _Step(
        'Lock FocusLock in recent apps',
        _recentsHowTo(h.manufacturer),
        recentsDone,
        recentsDone ? null : ('Done', () async => setState(() => recentsDone = true)),
      ),
      _Step(
        'Notifications allowed',
        'Needed to show the small Focus Guard notification that keeps the blocker alive.',
        h.notificationsAllowed,
        h.notificationsAllowed ? null : ('Allow', c.blocker.requestNotifications),
      ),
    ];
    final done = steps.where((s) => s.ok).length;
    return Scaffold(
      appBar: AppBar(title: const Text('Keep FocusLock running')),
      body: PageBody(children: [
        AppCard(
          color: done == steps.length ? AppColors.success.withValues(alpha: 0.1) : AppColors.warning.withValues(alpha: 0.1),
          child: Row(children: [
            Icon(done == steps.length ? Icons.verified_rounded : Icons.shield_moon_rounded,
                color: done == steps.length ? AppColors.success : AppColors.warning, size: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                done == steps.length
                    ? 'All set. "Close all apps" will not stop the blocker.'
                    : 'Phones like $brand close background apps to save battery. Finish these $done/${steps.length} steps so blocking keeps working after "Close all apps".',
                style: const TextStyle(height: 1.4),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        for (var i = 0; i < steps.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: AppCard(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: steps[i].ok ? AppColors.success : Theme.of(context).colorScheme.primary.withValues(alpha: 0.15),
                  child: steps[i].ok
                      ? const Icon(Icons.check, size: 16, color: Colors.white)
                      : Text('${i + 1}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(steps[i].title, style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(steps[i].detail, style: const TextStyle(fontSize: 13, height: 1.35)),
                  ]),
                ),
                if (steps[i].action != null)
                  TextButton(onPressed: steps[i].action!.$2, child: Text(steps[i].action!.$1)),
              ]),
            ),
          ),
        const SizedBox(height: 8),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: SwitchListTile(
            title: const Text('Always-on protection'),
            subtitle: const Text('Keeps a small "Focus Guard" notification so the phone does not close FocusLock. '
                'Turn off to show it only during sessions and schedules.'),
            value: c.keepAlive,
            onChanged: c.setKeepAlive,
          ),
        ),
        const SizedBox(height: 8),
        TextButton(onPressed: c.blocker.openAppSettings, child: const Text('Open FocusLock app settings')),
      ]),
    );
  }
}

class _Step {
  _Step(this.title, this.detail, this.ok, this.action);
  final String title;
  final String detail;
  final bool ok;
  final (String, Future<void> Function())? action;
}
