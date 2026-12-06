import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/platform/capabilities.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import 'help_content.dart';

/// Swipeable in-app tour, shown once after the first profile and any time from Help.
class TourScreen extends ConsumerStatefulWidget {
  const TourScreen({super.key});
  @override
  ConsumerState<TourScreen> createState() => _TourScreenState();
}

class _TourScreenState extends ConsumerState<TourScreen> {
  final _page = PageController();
  int index = 0;

  Future<void> _finish() async {
    await ref.read(appControllerProvider).markTourSeen();
    if (mounted) context.go('/home');
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile;
    if (p == null) return const SizedBox.shrink();
    final hi = c.helpHinglish;
    final cards = tourFor(p.mode, androidBlocking: PlatformCapabilities.current.appBlocking);
    final last = index == cards.length - 1;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 0),
                child: Row(children: [
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: true, label: Text('Hinglish')),
                      ButtonSegment(value: false, label: Text('English')),
                    ],
                    selected: {hi},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) => c.setHelpHinglish(s.first),
                  ),
                  const Spacer(),
                  TextButton(onPressed: _finish, child: Text(hi ? 'Skip' : 'Skip')),
                ]),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _page,
                  itemCount: cards.length,
                  onPageChanged: (i) => setState(() => index = i),
                  itemBuilder: (_, i) {
                    final t = cards[i];
                    return Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Container(
                          width: 150,
                          height: 150,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: AppColors.modeGradient(p.mode)),
                            borderRadius: BorderRadius.circular(44),
                          ),
                          child: Icon(t.icon, size: 80, color: Colors.white),
                        ),
                        const SizedBox(height: 36),
                        Text(hi ? t.titleHi : t.titleEn,
                            textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 14),
                        Text(hi ? t.bodyHi : t.bodyEn,
                            textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, height: 1.45)),
                      ]),
                    );
                  },
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < cards.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == index ? 22 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: i == index ? AppColors.primary : AppColors.primary.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ]),
              Padding(
                padding: const EdgeInsets.all(20),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: last
                        ? _finish
                        : () => _page.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOut),
                    child: Text(last ? (hi ? 'Shuru karein' : 'Let\'s start') : (hi ? 'Aage' : 'Next')),
                  ),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Help: tour, how-to videos and short articles (offline), in Hinglish or English.
class HelpScreen extends ConsumerWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final hi = c.helpHinglish;
    final videos = howToVideos.where((v) => (hi ? v.urlHi : v.urlEn).isNotEmpty).toList();
    return Scaffold(
      appBar: AppBar(title: Text(hi ? 'Madad aur tour' : 'Help & tour')),
      body: PageBody(children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Hinglish')),
            ButtonSegment(value: false, label: Text('English')),
          ],
          selected: {hi},
          showSelectedIcon: false,
          onSelectionChanged: (s) => c.setHelpHinglish(s.first),
        ),
        const SizedBox(height: 12),
        AppCard(
          onTap: () => context.push('/tour'),
          child: Row(children: [
            const Icon(Icons.tour_rounded, color: AppColors.primary, size: 32),
            const SizedBox(width: 12),
            Expanded(
              child: Text(hi ? 'App tour dobara dekho' : 'Take the app tour again',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            ),
            const Icon(Icons.chevron_right_rounded),
          ]),
        ),
        SectionHeader(hi ? 'How-to videos' : 'How-to videos'),
        if (videos.isEmpty)
          Text(hi ? 'Videos jald aa rahe hain.' : 'Videos are coming soon.',
              style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))
        else
          for (final v in videos)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppCard(
                onTap: () async {
                  final ok = await launchUrl(Uri.parse(hi ? v.urlHi : v.urlEn), mode: LaunchMode.externalApplication);
                  if (!ok && context.mounted) toast(context, 'Could not open the video');
                },
                child: Row(children: [
                  const Icon(Icons.smart_display_rounded, color: AppColors.danger, size: 30),
                  const SizedBox(width: 12),
                  Expanded(child: Text(hi ? v.titleHi : v.titleEn, style: const TextStyle(fontWeight: FontWeight.w600))),
                  const Icon(Icons.open_in_new_rounded, size: 18),
                ]),
              ),
            ),
        SectionHeader(hi ? 'Kaise karein' : 'How to'),
        for (final a in helpArticles)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: ExpansionTile(
                leading: Icon(a.icon, color: AppColors.primary),
                title: Text(hi ? a.titleHi : a.titleEn, style: const TextStyle(fontWeight: FontWeight.w600)),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, step) in (hi ? a.stepsHi : a.stepsEn).indexed)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${i + 1}. ', style: const TextStyle(fontWeight: FontWeight.w700)),
                        Expanded(child: Text(step, style: const TextStyle(height: 1.4))),
                      ]),
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 24),
      ]),
    );
  }
}
