import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Focus Guardian: PIN-protected parent controls for every child profile on this device.
class ParentDashboardScreen extends ConsumerStatefulWidget {
  const ParentDashboardScreen({super.key});
  @override
  ConsumerState<ParentDashboardScreen> createState() => _ParentDashboardScreenState();
}

class _ParentDashboardScreenState extends ConsumerState<ParentDashboardScreen> {
  bool checked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final ok = await requireParentPin(context, ref);
      if (!mounted) return;
      if (!ok) {
        context.pop();
      } else {
        setState(() => checked = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    if (!checked || !c.parentUnlocked) {
      return Scaffold(appBar: AppBar(title: const Text('Parent dashboard')), body: const Center(child: Icon(Icons.lock, size: 48)));
    }
    final kids = c.profiles.where((p) => p.isChild).toList();
    return PopScope(
      onPopInvokedWithResult: (_, __) => c.lockParent(),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Parent dashboard'),
          actions: [
            IconButton(
              tooltip: 'Lock',
              onPressed: () {
                c.lockParent();
                context.pop();
              },
              icon: const Icon(Icons.lock_rounded),
            ),
          ],
        ),
        body: PageBody(children: [
          const AppCard(
            child: Row(children: [
              Icon(Icons.privacy_tip_rounded, color: AppColors.primary),
              SizedBox(width: 12),
              Expanded(
                child: Text('Child data stays on this device. No public profiles, no ads, no leaderboards. '
                    'You can export or delete it any time in Settings.'),
              ),
            ]),
          ),
          if (kids.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: EmptyState(
                icon: Icons.child_care_rounded,
                title: 'No child profiles',
                message: 'Add a Primary or Middle School profile from Settings › Profiles.',
              ),
            ),
          for (final k in kids) _ChildCard(c: c, kid: k),
          const SectionHeader('Security'),
          AppCard(
            child: Column(children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.password_rounded),
                title: const Text('Change parent PIN'),
                onTap: () async {
                  final pin = await askText(context, 'New PIN (4–6 digits)', number: true);
                  if (pin == null || pin.length < 4) return;
                  await c.setPin(pin);
                  if (context.mounted) toast(context, 'PIN changed');
                },
              ),
            ]),
          ),
          const SizedBox(height: 32),
        ]),
      ),
    );
  }
}

class _ChildCard extends StatelessWidget {
  const _ChildCard({required this.c, required this.kid});
  final AppController c;
  final Profile kid;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final weekFrom = dateOnly(now).subtract(const Duration(days: 6));
    final sessions = c.sessions.where((s) => s.profileId == kid.id).toList();
    final today = sessions.where((s) => dayKey(s.start) == dayKey(now)).fold<int>(0, (a, s) => a + s.minutes);
    final week = sessions.where((s) => !s.start.isBefore(weekFrom)).fold<int>(0, (a, s) => a + s.minutes);
    final hw = c.tasks.where((t) => t.profileId == kid.id && t.kind == TaskKind.homework).toList();
    final hwDone = hw.where((t) => t.done).length;
    final hwPending = hw.where((t) => !t.done).length;
    final perDay = List.generate(7, (i) {
      final d = dayKey(now.subtract(Duration(days: 6 - i)));
      return sessions.where((s) => dayKey(s.start) == d).fold<int>(0, (a, s) => a + s.minutes);
    });
    final isActive = c.activeProfileId == kid.id;

    String report() => 'FocusLock weekly report – ${kid.name}\n'
        'Study time this week: ${fmtMinutes(week)} (target ${fmtMinutes(kid.dailyTargetMinutes)}/day)\n'
        'Homework: $hwDone done, $hwPending pending\n'
        'Stars: ${kid.points}';

    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              backgroundColor: AppColors.modeGradient(kid.mode).first,
              child: Text(kid.name.isEmpty ? '?' : kid.name[0], style: const TextStyle(color: Colors.white)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(kid.name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                Text([kid.mode.label, if (kid.grade.isNotEmpty) kid.grade].join(' · '), style: const TextStyle(fontSize: 12)),
              ]),
            ),
            if (!isActive)
              TextButton(
                onPressed: () async {
                  await c.switchProfile(kid.id, keepParentUnlocked: true);
                  if (context.mounted) toast(context, 'Now using ${kid.name}\'s profile');
                },
                child: const Text('Use profile'),
              ),
          ]),
          const SizedBox(height: 12),
          TwoUp(
            StatTile(icon: Icons.today_rounded, color: AppColors.primary, value: fmtMinutes(today), label: 'Today'),
            StatTile(icon: Icons.date_range_rounded, color: AppColors.blue, value: fmtMinutes(week), label: 'This week'),
          ),
          const SizedBox(height: 10),
          TwoUp(
            StatTile(icon: Icons.menu_book_rounded, color: AppColors.success, value: '$hwDone/${hw.length}', label: 'Homework done'),
            StatTile(icon: Icons.star_rounded, color: AppColors.star, value: '${kid.points}', label: 'Stars'),
          ),
          const SizedBox(height: 12),
          MiniBarChart(
            values: perDay,
            labels: List.generate(7, (i) => weekdayShort[now.subtract(Duration(days: 6 - i)).weekday - 1]),
            height: 120,
          ),
          const Divider(height: 28),
          const Text('Study settings', style: TextStyle(fontWeight: FontWeight.w700)),
          _stepper(context, 'Daily study target', kid.dailyTargetMinutes, 15, 15, 300,
              (v) => c.updateProfileById(kid.id, (p) => p.dailyTargetMinutes = v)),
          _stepper(context, 'Default session length', kid.defaultMinutes, 5, 5, 60,
              (v) => c.updateProfileById(kid.id, (p) => p.defaultMinutes = v)),
          _stepper(context, 'Automatic break every', kid.studyBlockMinutes, 5, 0, 60,
              (v) => c.updateProfileById(kid.id, (p) => p.studyBlockMinutes = v)),
          _stepper(context, 'Break length', kid.breakMinutes, 1, 0, 20,
              (v) => c.updateProfileById(kid.id, (p) => p.breakMinutes = v)),
          const Divider(height: 20),
          const Text('App lock', style: TextStyle(fontWeight: FontWeight.w700)),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Always block (24 hours)'),
            subtitle: const Text('Blocked apps stay locked all day, not only during study time. Give free time when you want.'),
            value: kid.alwaysBlock,
            onChanged: (v) => c.updateProfileById(kid.id, (p) => p.alwaysBlock = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Block phone Settings'),
            subtitle: const Text('While apps are locked the child cannot open phone Settings (no turning FocusLock off, '
                'force stop, changing time or uninstalling). Give free time when you need Settings.'),
            value: kid.blockPhoneSettings,
            onChanged: (v) => c.updateProfileById(kid.id, (p) => p.blockPhoneSettings = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Block these sites in browsers'),
            subtitle: const Text('youtube.com, instagram.com… in Chrome, Samsung Internet, Edge, Firefox, Opera'),
            value: kid.blockSites,
            onChanged: (v) => c.updateProfileById(kid.id, (p) => p.blockSites = v),
          ),
          Builder(builder: (context) {
            final ends = kid.freeTimeEnds;
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                ends == null
                    ? (kid.alwaysBlock ? 'Apps are locked now.' : 'Apps are locked only during sessions and schedules.')
                    : 'Free time until ${TimeOfDay.fromDateTime(ends).format(context)} – apps are open.',
                style: TextStyle(fontWeight: FontWeight.w600, color: ends == null ? AppColors.primary : AppColors.success),
              ),
              const SizedBox(height: 6),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final m in const [15, 30, 60])
                  ActionChip(
                    avatar: const Icon(Icons.lock_open_rounded, size: 16),
                    label: Text('Free time $m min'),
                    onPressed: () async {
                      await c.grantFreeTime(kid.id, m);
                      if (context.mounted) toast(context, '${kid.name} has $m minutes of free time');
                    },
                  ),
                if (ends != null)
                  ActionChip(
                    avatar: const Icon(Icons.lock_rounded, size: 16),
                    label: const Text('End free time'),
                    onPressed: () => c.grantFreeTime(kid.id, 0),
                  ),
              ]),
            ]);
          }),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('"Still awake?" checks'),
            subtitle: const Text('Gentle surprise check during study; a soft chime if there is no answer'),
            value: kid.awakeCheck,
            onChanged: (v) => c.updateProfileById(kid.id, (p) => p.awakeCheck = v),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Block Reels & Shorts'),
            value: kid.blockReels,
            onChanged: (v) => c.updateProfileById(kid.id, (p) => p.blockReels = v),
          ),
          const Divider(height: 20),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
              icon: const Icon(Icons.block_rounded),
              label: Text('Blocked apps (${kid.blockedApps.length})'),
              onPressed: () => context.push('/select-apps?profile=${kid.id}'),
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.schedule_rounded),
              label: const Text('Schedules'),
              onPressed: () async {
                if (!isActive) {
                  await c.switchProfile(kid.id, keepParentUnlocked: true);
                }
                if (context.mounted) context.push('/schedules');
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.card_giftcard_rounded),
              label: const Text('Rewards'),
              onPressed: () async {
                if (!isActive) {
                  await c.switchProfile(kid.id, keepParentUnlocked: true);
                }
                if (context.mounted) context.push('/achievements');
              },
            ),
            OutlinedButton.icon(
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copy weekly report'),
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: report()));
                if (context.mounted) toast(context, 'Report copied – share it only with people you choose');
              },
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _stepper(BuildContext context, String label, int value, int step, int min, int max, void Function(int) onChanged) {
    return Row(children: [
      Expanded(child: Text(label)),
      IconButton(onPressed: value - step < min ? null : () => onChanged(value - step), icon: const Icon(Icons.remove_circle_outline)),
      SizedBox(width: 56, child: Text(value == 0 ? 'Off' : '$value min', textAlign: TextAlign.center)),
      IconButton(onPressed: value + step > max ? null : () => onChanged(value + step), icon: const Icon(Icons.add_circle_outline)),
    ]);
  }
}
