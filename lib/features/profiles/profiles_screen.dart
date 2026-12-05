import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Profiles on this device (one per person / mode). Leaving a child profile needs the parent PIN.
class ProfilesScreen extends ConsumerWidget {
  const ProfilesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Profiles')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: const Text('Add profile'),
      ),
      body: PageBody(children: [
        for (final p in c.profiles)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AppCard(
              onTap: p.id == c.activeProfileId
                  ? null
                  : () async {
                      // switching away from (or into) a child profile is a parent action
                      if ((c.profile?.isChild ?? false) && !await requireParentPin(context, ref)) return;
                      await c.switchProfile(p.id);
                      if (context.mounted) context.go('/home');
                    },
              child: Row(children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: AppColors.modeGradient(p.mode)),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(p.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    Text([p.mode.label, if (p.grade.isNotEmpty) p.grade].join(' · '), style: const TextStyle(fontSize: 12)),
                  ]),
                ),
                if (p.id == c.activeProfileId)
                  const Chip(label: Text('Active'))
                else
                  const Icon(Icons.chevron_right_rounded),
              ]),
            ),
          ),
        if (c.hasActive)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Profiles cannot be switched while a focus session is running.'),
          ),
      ]),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final c = ref.read(appControllerProvider);
    if ((c.profile?.isChild ?? false) && !await requireParentPin(context, ref)) return;
    if (!context.mounted) return;
    final mode = await showDialog<UserMode>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Profile type'),
        children: [
          for (final m in UserMode.values)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, m),
              child: ListTile(title: Text(m.label), subtitle: Text(m.subtitle)),
            ),
        ],
      ),
    );
    if (mode == null || !context.mounted) return;
    if (mode.isChild && !await requireParentPin(context, ref)) return;
    if (!context.mounted) return;
    final name = await askText(context, mode.isChild ? "Child's first name" : 'Name');
    if (name == null || !context.mounted) return;
    final grade = await askText(context, 'Class / grade / role (optional)');
    await c.createProfile(name: name, mode: mode, grade: grade ?? '');
    if (context.mounted) context.go('/home');
  }
}
