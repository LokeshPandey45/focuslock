import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';

/// Stars / points, reward goals (parent-configured for kids) and achievement badges.
class AchievementsScreen extends ConsumerWidget {
  const AchievementsScreen({super.key, this.showBack = true});
  final bool showBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile;
    if (p == null) return const SizedBox.shrink();
    final kid = p.isChild;
    return Scaffold(
      appBar: AppBar(title: Text(kid ? 'Rewards & trophies' : 'Achievements'), automaticallyImplyLeading: showBack),
      body: PageBody(children: [
        GradientHeader(
          mode: p.mode,
          title: '${p.points} ${kid ? 'stars' : 'focus points'}',
          subtitle: kid
              ? 'Earn stars by finishing homework and study sessions.'
              : '1 point per 5 focused minutes, +5 for every completed session.',
          icon: kid ? Icons.star_rounded : Icons.workspace_premium_rounded,
        ),
        SectionHeader(kid ? 'Reward goals' : 'Personal rewards',
            action: 'Add',
            onAction: () async {
              if (kid && !await requireParentPin(context, ref)) return;
              if (!context.mounted) return;
              final title = await askText(context, 'Reward', hint: 'e.g. 30 min cartoon time');
              if (title == null || title.trim().isEmpty || !context.mounted) return;
              final cost = await askText(context, 'Cost in ${kid ? 'stars' : 'points'}', initial: '20', number: true);
              await c.addReward(title, int.tryParse(cost ?? '') ?? 20);
            }),
        if (c.myRewards.isEmpty)
          const Text('No rewards yet.')
        else
          for (final r in c.myRewards)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                child: Row(children: [
                  const Icon(Icons.card_giftcard_rounded, color: AppColors.star, size: 32),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(r.title, style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      ThinProgress(p.points / (r.cost == 0 ? 1 : r.cost), color: AppColors.star),
                      const SizedBox(height: 4),
                      Text('${p.points > r.cost ? r.cost : p.points}/${r.cost} · redeemed ${r.redeemedCount}×',
                          style: const TextStyle(fontSize: 12)),
                    ]),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: p.points >= r.cost
                        ? () async {
                            // Kids need a parent to approve redeeming a reward.
                            if (kid && !await requireParentPin(context, ref)) return;
                            final ok = await c.redeemReward(r.id);
                            if (kid) c.lockParent();
                            if (context.mounted) toast(context, ok ? 'Enjoy: ${r.title} 🎉' : 'Not enough points');
                          }
                        : null,
                    child: const Text('Redeem'),
                  ),
                ]),
              ),
            ),
        const SectionHeader('Badges'),
        GridView.count(
          crossAxisCount: MediaQuery.sizeOf(context).width > 600 ? 3 : 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.05,
          children: [
            for (final b in c.badges)
              AppCard(
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(Icons.emoji_events_rounded, size: 40, color: b.earned ? AppColors.star : Colors.grey.withValues(alpha: 0.5)),
                  const SizedBox(height: 6),
                  Text(b.title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(b.description, textAlign: TextAlign.center, style: const TextStyle(fontSize: 11), maxLines: 2),
                  const SizedBox(height: 6),
                  if (!b.earned) ThinProgress(b.progress, height: 5),
                ]),
              ),
          ],
        ),
        const SizedBox(height: 32),
      ]),
    );
  }
}
