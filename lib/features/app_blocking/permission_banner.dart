import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/capabilities.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Shows what is needed for blocking on this device.
class PermissionBanner extends ConsumerWidget {
  const PermissionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final caps = PlatformCapabilities.current;
    if (!caps.appBlocking) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: AppCard(
          child: Row(children: [
            const Icon(Icons.info_outline_rounded, color: AppColors.blue),
            const SizedBox(width: 12),
            Expanded(child: Text(caps.blockingNote, style: const TextStyle(fontSize: 13, height: 1.4))),
          ]),
        ),
      );
    }
    if (c.permissionGranted && c.blockerKilled) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: AppCard(
          color: AppColors.danger.withValues(alpha: 0.1),
          onTap: () => context.push('/protection'),
          child: const Row(children: [
            Icon(Icons.error_rounded, color: AppColors.danger),
            SizedBox(width: 10),
            Expanded(
              child: Text('Your phone stopped the blocker. Tap to fix and keep it running after "Close all apps".',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            Icon(Icons.chevron_right_rounded),
          ]),
        ),
      );
    }
    if (c.permissionGranted && !c.health.batteryUnrestricted && c.health.aggressiveOem) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: AppCard(
          onTap: () => context.push('/protection'),
          child: const Row(children: [
            Icon(Icons.battery_alert_rounded, color: AppColors.warning),
            SizedBox(width: 10),
            Expanded(child: Text('Keep FocusLock running: 3 quick steps so "Close all apps" does not stop blocking.')),
            Icon(Icons.chevron_right_rounded),
          ]),
        ),
      );
    }
    if (c.permissionGranted) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: AppCard(
        color: const Color(0xFFFFF4E5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.warning),
            SizedBox(width: 10),
            Expanded(
              child: Text('Turn on app blocking',
                  style: TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF6B3E00))),
            ),
          ]),
          const SizedBox(height: 6),
          Text(
            c.bankSafe
                ? 'Bank-safe mode needs Usage access and "Display over other apps" to block distracting apps.'
                : 'FocusLock needs Android Accessibility permission to see which app is open and block distracting apps. '
                    'Nothing is recorded or sent anywhere. Bank app not opening? Use Bank-safe mode in Settings.',
            style: TextStyle(fontSize: 13, height: 1.4, color: Color(0xFF6B3E00)),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () => showPermissionGuide(context, ref),
            style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
            child: const Text('Enable now'),
          ),
        ]),
      ),
    );
  }
}

Future<void> showPermissionGuide(BuildContext context, WidgetRef ref) {
  final c = ref.read(appControllerProvider);
  if (c.bankSafe) {
    context.push('/blocking-mode');
    return Future.value();
  }
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Enable app blocking'),
      content: const SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('1. Tap "Open settings".'),
            SizedBox(height: 6),
            Text('2. Open "Installed apps" / "Downloaded apps".'),
            SizedBox(height: 6),
            Text('3. Choose "FocusLock App Blocker" and turn it ON.'),
            SizedBox(height: 6),
            Text('4. Come back to FocusLock.'),
            SizedBox(height: 14),
            Text('Seeing "App was denied access" or "Restricted setting"?',
                style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(height: 4),
            Text('Android blocks this for apps installed from WhatsApp, Chrome or a file manager. '
                'Tap "App info" below → ⋮ (top right) → "Allow restricted settings" → confirm with your PIN, '
                'then turn the blocker ON again.',
                style: TextStyle(fontSize: 13)),
            SizedBox(height: 12),
            Text(
              'Tip: On Xiaomi, Oppo, Vivo, Realme and Samsung phones also allow FocusLock to run in background '
              '(Battery > No restrictions), otherwise the phone may stop the blocker.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
        TextButton(
          onPressed: () {
            Navigator.pop(ctx);
            c.blocker.openAppSettings();
          },
          child: const Text('App info'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(ctx);
            c.blocker.openPermissionSettings();
          },
          child: const Text('Open settings'),
        ),
      ],
    ),
  );
}
