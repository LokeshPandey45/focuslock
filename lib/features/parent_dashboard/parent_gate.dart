import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Wraps parent-only screens. On a child profile they need the parent PIN first.
class ParentGate extends ConsumerWidget {
  const ParentGate({super.key, required this.child, this.showBack = true});
  final Widget child;
  final bool showBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final kid = c.profile?.isChild ?? false;
    if (!kid || c.parentUnlocked) return child;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: showBack),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.12), shape: BoxShape.circle),
              child: const Icon(Icons.lock_rounded, size: 56, color: AppColors.primary),
            ),
            const SizedBox(height: 20),
            const Text('Parent area', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            const Text('Settings are locked by a parent.\nAsk your mummy or papa to open this.',
                textAlign: TextAlign.center, style: TextStyle(height: 1.4)),
            const SizedBox(height: 24),
            FilledButton.icon(
              icon: const Icon(Icons.pin_rounded),
              label: const Text('Parent: enter PIN'),
              onPressed: () => requireParentPin(context, ref),
            ),
          ]),
        ),
      ),
    );
  }
}
