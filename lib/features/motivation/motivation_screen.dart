import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/services/focus_sounds.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import 'thoughts.dart';

/// "Aaj ka vichaar" card for dashboards. Tap opens the animated player.
class ThoughtCard extends ConsumerWidget {
  const ThoughtCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile;
    if (p == null) return const SizedBox.shrink();
    final t = thoughtOfTheDay(p.mode, DateTime.now());
    final hi = c.helpHinglish;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: AppCard(
        onTap: () => context.push('/motivation'),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.format_quote_rounded, color: AppColors.primary, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(hi ? 'Aaj ka vichaar' : 'Thought of the day',
                  style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              Text(hi ? t.hi : t.en, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, height: 1.35)),
              if (t.by != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('— ${t.by}', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic)),
                ),
            ]),
          ),
          const Icon(Icons.play_circle_rounded, color: AppColors.primary),
        ]),
      ),
    );
  }
}

/// Full-screen animated motivation player: moving colours, stars, word-by-word thoughts and music.
class MotivationScreen extends ConsumerStatefulWidget {
  const MotivationScreen({super.key});
  @override
  ConsumerState<MotivationScreen> createState() => _MotivationScreenState();
}

class _MotivationScreenState extends ConsumerState<MotivationScreen> with TickerProviderStateMixin {
  late final AnimationController _bg = AnimationController(vsync: this, duration: const Duration(seconds: 24))..repeat();
  late AnimationController _words;
  late List<Thought> list;
  int index = 0;
  Timer? _auto;
  bool music = false;
  bool paused = false;

  @override
  void initState() {
    super.initState();
    final c = ref.read(appControllerProvider);
    final mode = c.profile?.mode;
    list = mode == null ? List.of(thoughts) : thoughtsFor(mode);
    list.shuffle(math.Random(DateTime.now().day));
    // start with today's thought
    if (mode != null) {
      final today = thoughtOfTheDay(mode, DateTime.now());
      list.remove(today);
      list.insert(0, today);
    }
    _words = AnimationController(vsync: this, duration: _durFor(list[0]))..forward();
    _schedule();
  }

  Duration _durFor(Thought t) {
    final hi = ref.read(appControllerProvider).helpHinglish;
    final n = (hi ? t.hi : t.en).split(' ').length;
    return Duration(milliseconds: 400 + n * 220);
  }

  void _schedule() {
    _auto?.cancel();
    if (paused) return;
    _auto = Timer(const Duration(seconds: 9), () => _go(1));
  }

  void _go(int d) {
    setState(() => index = (index + d) % list.length);
    _words.duration = _durFor(list[index]);
    _words.forward(from: 0);
    _schedule();
  }

  Future<void> _toggleMusic() async {
    final player = FocusSoundPlayer.instance;
    if (music) {
      await player.stop();
    } else {
      final kid = ref.read(appControllerProvider).profile?.isChild ?? false;
      await player.play(kid ? FocusSound.piano : FocusSound.flute, vol: 0.5);
    }
    setState(() => music = !music);
  }

  @override
  void dispose() {
    _auto?.cancel();
    _bg.dispose();
    _words.dispose();
    if (music) FocusSoundPlayer.instance.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final hi = c.helpHinglish;
    final t = list[index];
    final words = (hi ? t.hi : t.en).split(' ');
    return Scaffold(
      body: GestureDetector(
        onHorizontalDragEnd: (d) => _go((d.primaryVelocity ?? 0) < 0 ? 1 : -1),
        onTap: () => _go(1),
        child: Stack(fit: StackFit.expand, children: [
          AnimatedBuilder(
            animation: _bg,
            builder: (_, __) => CustomPaint(painter: _SkyPainter(_bg.value, index)),
          ),
          SafeArea(
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                child: Row(children: [
                  IconButton(onPressed: () => context.pop(), icon: const Icon(Icons.close_rounded, color: Colors.white)),
                  const Spacer(),
                  TextButton(
                    onPressed: () {
                      c.setHelpHinglish(!hi);
                      _words.forward(from: 0);
                    },
                    child: Text(hi ? 'English' : 'Hinglish', style: const TextStyle(color: Colors.white)),
                  ),
                ]),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: AnimatedBuilder(
                        animation: _words,
                        builder: (_, __) {
                          final shown = _words.value * (words.length + 1);
                          return Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.format_quote_rounded, color: Colors.white.withValues(alpha: 0.5), size: 56),
                            const SizedBox(height: 12),
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 10,
                              runSpacing: 6,
                              children: [
                                for (var i = 0; i < words.length; i++)
                                  Opacity(
                                    opacity: (shown - i).clamp(0.0, 1.0).toDouble(),
                                    child: Transform.translate(
                                      offset: Offset(0, 12 * (1 - (shown - i).clamp(0.0, 1.0).toDouble())),
                                      child: Text(words[i],
                                          style: const TextStyle(
                                              color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800, height: 1.3)),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 18),
                            Opacity(
                              opacity: (shown - words.length).clamp(0.0, 1.0).toDouble(),
                              child: Text(t.by == null ? 'FocusLock' : '— ${t.by}',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.85), fontSize: 16, fontStyle: FontStyle.italic)),
                            ),
                          ]);
                        },
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  _round(Icons.skip_previous_rounded, () => _go(-1)),
                  _round(paused ? Icons.play_arrow_rounded : Icons.pause_rounded, () {
                    setState(() => paused = !paused);
                    _schedule();
                  }),
                  _round(Icons.skip_next_rounded, () => _go(1)),
                  _round(music ? Icons.music_note_rounded : Icons.music_off_rounded, _toggleMusic),
                  _round(Icons.share_rounded, () {
                    Share.share('"${hi ? t.hi : t.en}"${t.by != null ? ' — ${t.by}' : ''}\n\n– FocusLock: Focus. Learn. Achieve.');
                  }),
                ]),
              ),
            ]),
          ),
        ]),
      ),
    );
  }

  Widget _round(IconData icon, VoidCallback onTap) => Material(
        color: Colors.white.withValues(alpha: 0.14),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(14), child: Icon(icon, color: Colors.white, size: 26)),
        ),
      );
}

/// Drifting colour blobs + twinkling stars. [t] goes 0..1 and repeats.
class _SkyPainter extends CustomPainter {
  _SkyPainter(this.t, this.seed);
  final double t;
  final int seed;

  static const palettes = [
    [Color(0xFF2B1B6B), Color(0xFF5B4BE8), Color(0xFF2F80ED), Color(0xFFF65C8A)],
    [Color(0xFF0E1430), Color(0xFF22C1C3), Color(0xFF5B4BE8), Color(0xFFF5B400)],
    [Color(0xFF1E0F3C), Color(0xFFFF9A62), Color(0xFFF65C8A), Color(0xFF5B4BE8)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final pal = palettes[seed % palettes.length];
    canvas.drawRect(Offset.zero & size, Paint()..color = pal[0]);
    final w = size.width, h = size.height;
    for (var i = 0; i < 3; i++) {
      final a = 2 * math.pi * (t + i / 3);
      final center = Offset(w * (0.5 + 0.35 * math.cos(a + i)), h * (0.45 + 0.3 * math.sin(a * 1.3 + i)));
      final r = math.max(w, h) * (0.45 + 0.08 * math.sin(a * 2));
      canvas.drawCircle(
        center,
        r,
        Paint()
          ..shader = RadialGradient(colors: [pal[i + 1].withValues(alpha: 0.55), pal[i + 1].withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: center, radius: r)),
      );
    }
    final rnd = math.Random(7);
    final star = Paint()..color = Colors.white;
    for (var i = 0; i < 70; i++) {
      final x = rnd.nextDouble() * w, y = rnd.nextDouble() * h;
      final tw = 0.5 + 0.5 * math.sin(2 * math.pi * (t * 6 + rnd.nextDouble()));
      star.color = Colors.white.withValues(alpha: 0.15 + 0.6 * tw);
      canvas.drawCircle(Offset(x, y), 0.8 + 1.4 * rnd.nextDouble(), star);
    }
  }

  @override
  bool shouldRepaint(covariant _SkyPainter old) => old.t != t || old.seed != seed;
}
