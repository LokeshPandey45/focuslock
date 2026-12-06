import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/capabilities.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import 'permission_banner.dart';

/// Pick which apps to block for a profile (current one by default).
class SelectAppsScreen extends ConsumerStatefulWidget {
  const SelectAppsScreen({super.key, this.profileId});
  final String? profileId;
  @override
  ConsumerState<SelectAppsScreen> createState() => _SelectAppsScreenState();
}

class _SelectAppsScreenState extends ConsumerState<SelectAppsScreen> {
  late Set<String> selected;
  String query = '';
  late Profile target;

  static const suggested = [
    'com.instagram.android',
    'com.facebook.katana',
    'com.google.android.youtube',
    'com.google.android.apps.youtube.kids',
    'com.google.android.apps.youtube.music',
    'com.instagram.lite',
    'com.facebook.lite',
    'in.mohalla.video',
    'com.eterno.shortvideos',
    'com.zhiliaoapp.musically',
    'com.snapchat.android',
    'com.twitter.android',
    'com.reddit.frontpage',
    'in.mohalla.sharechat',
    'com.netflix.mediaclient',
  ];

  @override
  void initState() {
    super.initState();
    final c = ref.read(appControllerProvider);
    target = c.profiles.firstWhere((p) => p.id == (widget.profileId ?? c.activeProfileId), orElse: () => c.profile!);
    selected = target.blockedApps.toSet();
    c.loadInstalledApps();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final caps = PlatformCapabilities.current;
    final apps = c.installedApps
        .where((a) => query.isEmpty || a.name.toLowerCase().contains(query) || a.package.contains(query))
        .toList();
    final installed = c.installedApps.map((a) => a.package).toSet();
    final sugg = apps.where((a) => suggested.contains(a.package)).toList();
    final others = apps.where((a) => !suggested.contains(a.package)).toList();
    // packages selected but not installed (e.g. defaults, or on web)
    final missing = selected.where((p) => !installed.contains(p)).toList();

    return Scaffold(
      appBar: AppBar(title: Text(target.id == c.activeProfileId ? 'Select apps to block' : 'Apps blocked for ${target.name}')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search installed apps'),
            onChanged: (v) => setState(() => query = v.toLowerCase().trim()),
          ),
        ),
        Expanded(
          child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
            if (!caps.installedAppList) const PermissionBanner(),
            if (c.appsLoading) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
            if (missing.isNotEmpty) ...[
              const SectionHeader('Selected'),
              for (final p in missing) _tile(p, c.appName(p)),
            ],
            if (sugg.isNotEmpty) ...[
              const SectionHeader('Top time wasters'),
              for (final a in sugg) _tile(a.package, a.name),
            ],
            if (others.isNotEmpty) ...[
              const SectionHeader('All apps'),
              for (final a in others) _tile(a.package, a.name),
            ],
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () async {
                  await c.setBlockedApps(selected.toList(), profileId: target.id);
                  if (context.mounted) {
                    toast(context, '${selected.length} apps will be blocked');
                    context.pop();
                  }
                },
                child: Text('Save selection (${selected.length})'),
              ),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _tile(String pkg, String name) {
    final on = selected.contains(pkg);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        onTap: () => setState(() => on ? selected.remove(pkg) : selected.add(pkg)),
        child: Row(children: [
          AppIconView(pkg, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
              Text(pkg, style: TextStyle(fontSize: 11, color: Theme.of(context).colorScheme.onSurfaceVariant)),
            ]),
          ),
          Checkbox(value: on, onChanged: (_) => setState(() => on ? selected.remove(pkg) : selected.add(pkg))),
        ]),
      ),
    );
  }
}
