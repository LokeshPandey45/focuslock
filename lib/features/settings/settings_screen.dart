import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/platform/capabilities.dart';
import '../../core/services/focus_sounds.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../app_blocking/permission_banner.dart';
import 'backup.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile;
    if (p == null) return const SizedBox.shrink();
    final kid = p.isChild;
    final caps = PlatformCapabilities.current;

    Future<bool> guard() async => !kid || await requireParentPin(context, ref);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          if (kid)
            TextButton.icon(
              onPressed: c.lockParent,
              icon: const Icon(Icons.lock_rounded),
              label: const Text('Lock'),
            ),
        ],
      ),
      body: PageBody(children: [
        AppCard(
          onTap: () => context.push('/profiles'),
          child: Row(children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: AppColors.modeGradient(p.mode).first,
              child: Text(p.name.isEmpty ? '?' : p.name[0].toUpperCase(),
                  style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text([p.mode.label, if (p.grade.isNotEmpty) p.grade].join(' · '), style: const TextStyle(fontSize: 12)),
              ]),
            ),
            const Text('Switch'),
            const Icon(Icons.chevron_right_rounded),
          ]),
        ),
        const SectionHeader('General'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(children: [
            SwitchListTile(
              secondary: const Icon(Icons.dark_mode_rounded),
              title: const Text('Dark mode'),
              value: c.darkMode,
              onChanged: c.setDarkMode,
            ),
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: const Text('Name & class / role'),
              subtitle: Text(p.grade.isEmpty ? p.name : '${p.name} · ${p.grade}'),
              onTap: () async {
                if (!await guard() || !context.mounted) return;
                final n = await askText(context, 'Name', initial: p.name);
                if (n == null || !context.mounted) return;
                final g = await askText(context, 'Class / course / role', initial: p.grade);
                await c.updateProfile((x) {
                  if (n.trim().isNotEmpty) x.name = n.trim();
                  x.grade = (g ?? x.grade).trim();
                });
              },
            ),
          ]),
        ),
        const SectionHeader('Focus'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.timer_rounded),
              title: const Text('Focus duration'),
              trailing: Text('${p.defaultMinutes} min'),
              onTap: () async {
                if (!await guard() || !context.mounted) return;
                final v = await askText(context, 'Default minutes', initial: '${p.defaultMinutes}', number: true);
                final n = int.tryParse(v ?? '');
                if (n != null && n > 0 && n <= 240) await c.updateProfile((x) => x.defaultMinutes = n);
              },
            ),
            ListTile(
              leading: const Icon(Icons.flag_rounded),
              title: const Text('Daily study / work target'),
              trailing: Text(fmtMinutes(p.dailyTargetMinutes)),
              onTap: () async {
                if (!await guard() || !context.mounted) return;
                final v = await askText(context, 'Daily target (minutes)', initial: '${p.dailyTargetMinutes}', number: true);
                final n = int.tryParse(v ?? '');
                if (n != null && n > 0) await c.updateProfile((x) => x.dailyTargetMinutes = n);
              },
            ),
            ListTile(
              leading: const Icon(Icons.headphones_rounded),
              title: const Text('Focus sounds'),
              subtitle: const Text('Binaural beats, Om, brown/pink noise, rain'),
              trailing: Text(FocusSound.parse(p.focusSound).label),
              onTap: () => context.push('/sounds'),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.bedtime_off_rounded),
              title: const Text('"Still awake?" checks'),
              subtitle: Text(kid
                  ? 'Managed in the Parent dashboard'
                  : 'A surprise check every 8–12 min of focus. No answer in 15 s = alarm until you shake the phone'),
              value: p.awakeCheck,
              onChanged: kid ? null : (v) => c.updateProfile((x) => x.awakeCheck = v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.shield_rounded),
              title: const Text('Strict mode'),
              subtitle: Text(kid
                  ? 'Always on for child profiles'
                  : 'Cannot pause or stop a session; FocusLock settings are blocked while blocking is active'),
              value: p.effectiveStrict,
              onChanged: kid
                  ? null
                  : (v) async {
                      if (v &&
                          !await confirm(context, 'Turn on strict mode?',
                              'You will not be able to stop sessions early. Use it when you really want no escape.',
                              ok: 'Turn on')) {
                        return;
                      }
                      await c.updateProfile((x) => x.strictMode = v);
                    },
            ),
          ]),
        ),
        const SectionHeader('App blocking'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(children: [
            ListTile(
              leading: Icon(
                caps.appBlocking ? (c.permissionGranted ? Icons.check_circle_rounded : Icons.error_rounded) : Icons.info_rounded,
                color: caps.appBlocking ? (c.permissionGranted ? AppColors.success : AppColors.warning) : AppColors.blue,
              ),
              title: Text(caps.appBlocking ? (c.permissionGranted ? 'Blocker is ON' : 'Blocker permission needed') : 'Blocking on ${caps.platformName}'),
              subtitle: Text(caps.blockingNote),
              onTap: caps.appBlocking ? () => showPermissionGuide(context, ref) : null,
            ),
            ListTile(
              leading: const Icon(Icons.tune_rounded),
              title: const Text('Blocking mode'),
              subtitle: Text(c.bankSafe
                  ? 'Bank-safe – banking apps work (no Reels-only or website blocking)'
                  : 'Strongest – switch to Bank-safe if a banking app refuses to open'),
              trailing: Text(c.bankSafe ? 'Bank-safe' : 'Strongest'),
              onTap: () => context.push('/blocking-mode'),
            ),
            ListTile(
              leading: Icon(Icons.shield_rounded, color: c.blockerKilled ? AppColors.danger : null),
              title: const Text('Keep FocusLock running'),
              subtitle: const Text('Stop the phone from closing the blocker (battery, autostart, recents)'),
              onTap: () => context.push('/protection'),
            ),
            ListTile(
              leading: const Icon(Icons.apps_rounded),
              title: const Text('Manage blocked apps'),
              trailing: Text('${p.blockedApps.length}'),
              onTap: () async {
                if (await guard() && context.mounted) context.push('/select-apps');
              },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.lock_clock_rounded),
              title: const Text('Always block these apps'),
              subtitle: Text(kid ? 'Managed in the Parent dashboard' : 'Blocked all day, not only during sessions and schedules'),
              value: p.alwaysBlock,
              onChanged: kid ? null : (v) => c.updateProfile((x) => x.alwaysBlock = v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.public_off_rounded),
              title: const Text('Block these sites in browsers'),
              subtitle: Text(c.bankSafe
                  ? 'Needs Strongest blocking mode'
                  : 'youtube.com, instagram.com… in Chrome and other browsers'),
              value: p.blockSites,
              onChanged: (v) async {
                if (await guard()) await c.updateProfile((x) => x.blockSites = v);
              },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.video_library_rounded),
              title: const Text('Block Reels & Shorts'),
              subtitle: Text(c.bankSafe
                  ? 'Needs Strongest blocking mode'
                  : 'During focus, close Instagram Reels / YouTube Shorts but keep the app usable (best effort)'),
              value: p.blockReels,
              onChanged: (v) async {
                if (await guard()) await c.updateProfile((x) => x.blockReels = v);
              },
            ),
            ListTile(
              leading: const Icon(Icons.schedule_rounded),
              title: const Text('Schedules'),
              trailing: Text('${c.mySchedules.where((s) => s.enabled).length} active'),
              onTap: () => context.push('/schedules'),
            ),
          ]),
        ),
        const SectionHeader('More'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.auto_awesome_rounded),
              title: const Text('Motivation'),
              subtitle: const Text('Animated thoughts with music – share on WhatsApp'),
              onTap: () => context.push('/motivation'),
            ),
            ListTile(
              leading: const Icon(Icons.help_rounded),
              title: const Text('Help & app tour'),
              subtitle: const Text('Tour, how-to videos and guides (Hinglish / English)'),
              onTap: () => context.push('/help'),
            ),
            ListTile(
              leading: const Icon(Icons.family_restroom_rounded),
              title: const Text('Parent dashboard'),
              onTap: () => context.push('/parent'),
            ),
            ListTile(
              leading: const Icon(Icons.emoji_events_rounded),
              title: const Text('Achievements & rewards'),
              onTap: () => context.push('/achievements'),
            ),
            ListTile(
              leading: const Icon(Icons.calendar_month_rounded),
              title: const Text('Study calendar'),
              onTap: () => context.push('/calendar'),
            ),
            ListTile(
              leading: const Icon(Icons.menu_book_rounded),
              title: const Text('Homework tracker'),
              onTap: () => context.push('/homework'),
            ),
          ]),
        ),
        const SectionHeader('Privacy & data'),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(children: [
            const ListTile(
              leading: Icon(Icons.lock_person_rounded),
              title: Text('Stored only on this device'),
              subtitle: Text('No account, no ads, no tracking. Uninstalling the app deletes the data – keep a backup.'),
            ),
            ListTile(
              leading: const Icon(Icons.backup_rounded),
              title: const Text('Backup to file'),
              subtitle: const Text('Save a backup to Google Drive, Files or WhatsApp. Do this before changing phones.'),
              onTap: () async {
                if (await guard() && context.mounted) await shareBackup(context, ref);
              },
            ),
            ListTile(
              leading: const Icon(Icons.restore_rounded),
              title: const Text('Restore from backup'),
              subtitle: const Text('Replaces the data on this phone with a backup file'),
              onTap: () => pickAndRestore(context, ref),
            ),
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('Copy data as text'),
              onTap: () async {
                if (!await guard()) return;
                await Clipboard.setData(ClipboardData(text: c.exportJson()));
                if (context.mounted) toast(context, 'Data copied to clipboard');
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever_rounded, color: AppColors.danger),
              title: const Text('Delete all data', style: TextStyle(color: AppColors.danger)),
              onTap: () async {
                if (c.hasPin && !await requireParentPin(context, ref)) return;
                if (!context.mounted) return;
                if (await confirm(context, 'Delete everything?',
                    'All profiles, plans, statistics and the parent PIN will be removed from this device. This cannot be undone.',
                    ok: 'Delete')) {
                  await c.deleteAllData();
                }
              },
            ),
          ]),
        ),
        const SizedBox(height: 16),
        Center(
          child: Text('FocusLock 1.1 (build 2) · Focus. Learn. Achieve.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12)),
        ),
        const SizedBox(height: 24),
      ]),
    );
  }
}
