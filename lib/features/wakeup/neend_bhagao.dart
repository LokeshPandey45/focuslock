import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio/just_audio.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../core/services/focus_sounds.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/providers/app_controller.dart';

// =====================================================================================
// "Neend Bhagao": games and moves that wake you up during a focus session.
// =====================================================================================

final _rng = math.Random();

/// Looping alarm (adults) or soft chime (kids). Separate from the focus-sound player.
class WakeAlarm {
  WakeAlarm._();
  static final WakeAlarm instance = WakeAlarm._();
  AudioPlayer? _p;
  Timer? _buzz;

  Future<void> start({required bool kid}) async {
    try {
      final p = _p ??= AudioPlayer();
      await p.setAsset(kid ? 'assets/sounds/chime_loop.m4a' : 'assets/sounds/alarm_loop.m4a');
      await p.setLoopMode(LoopMode.one);
      await p.setVolume(0.35);
      p.play();
      var v = 0.35;
      _buzz?.cancel();
      _buzz = Timer.periodic(const Duration(seconds: 2), (_) {
        HapticFeedback.heavyImpact();
        if (v < 1) {
          v = math.min(1.0, v + 0.15); // gets louder
          p.setVolume(v);
        }
      });
    } catch (e) {
      debugPrint('WakeAlarm failed: $e');
    }
  }

  Future<void> stop() async {
    _buzz?.cancel();
    _buzz = null;
    try {
      await _p?.stop();
    } catch (_) {}
  }
}

/// Counts phone shakes. Falls back to a tap button where there is no motion sensor.
class ShakeCounter extends StatefulWidget {
  const ShakeCounter({super.key, required this.target, required this.onDone, this.label = 'Shake the phone!'});
  final int target;
  final VoidCallback onDone;
  final String label;
  @override
  State<ShakeCounter> createState() => _ShakeCounterState();
}

class _ShakeCounterState extends State<ShakeCounter> {
  StreamSubscription<UserAccelerometerEvent>? _sub;
  int count = 0;
  DateTime _last = DateTime(2000);
  bool sensorSeen = false;
  bool showTap = false;
  Timer? _fallback;

  @override
  void initState() {
    super.initState();
    try {
      _sub = userAccelerometerEventStream().listen((e) {
        sensorSeen = true;
        final m = math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z);
        final now = DateTime.now();
        if (m > 13 && now.difference(_last).inMilliseconds > 300) {
          _last = now;
          _bump();
        }
      }, onError: (_) => setState(() => showTap = true));
    } catch (_) {
      showTap = true;
    }
    _fallback = Timer(const Duration(seconds: 3), () {
      if (!sensorSeen && mounted) setState(() => showTap = true);
    });
  }

  void _bump() {
    if (count >= widget.target) return;
    HapticFeedback.selectionClick();
    setState(() => count++);
    if (count >= widget.target) widget.onDone();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _fallback?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Text(widget.label, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 16),
      SizedBox(
        width: 180,
        height: 180,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox(
            width: 180,
            height: 180,
            child: CircularProgressIndicator(
              value: count / widget.target,
              strokeWidth: 14,
              color: AppColors.star,
              backgroundColor: Colors.white.withValues(alpha: 0.15),
            ),
          ),
          Text('$count / ${widget.target}', style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800)),
        ]),
      ),
      if (showTap) ...[
        const SizedBox(height: 16),
        FilledButton(onPressed: _bump, child: const Text('No sensor? Tap here')),
      ],
    ]);
  }
}

// ---------------------------------------------------------------- reflex check (alertness score)

/// 5 rounds: a circle appears after a random delay; tap it fast. Score 0..100 from reaction time.
class ReflexCheck extends StatefulWidget {
  const ReflexCheck({super.key, required this.title, required this.onDone});
  final String title;
  final void Function(int score) onDone;
  @override
  State<ReflexCheck> createState() => _ReflexCheckState();
}

class _ReflexCheckState extends State<ReflexCheck> {
  static const rounds = 5;
  int round = 0;
  bool visible = false;
  Offset pos = const Offset(.5, .5);
  DateTime? shownAt;
  final times = <int>[];
  Timer? _t;
  String hint = 'Tap the circle as fast as you can';

  @override
  void initState() {
    super.initState();
    _next();
  }

  void _next() {
    visible = false;
    _t?.cancel();
    _t = Timer(Duration(milliseconds: 700 + _rng.nextInt(900)), () {
      if (!mounted) return;
      setState(() {
        visible = true;
        pos = Offset(.15 + _rng.nextDouble() * .7, .15 + _rng.nextDouble() * .7);
        shownAt = DateTime.now();
      });
    });
  }

  void _tapCircle() {
    times.add(DateTime.now().difference(shownAt!).inMilliseconds);
    round++;
    if (round >= rounds) {
      final avg = times.reduce((a, b) => a + b) / times.length;
      widget.onDone((100 - (avg - 250) / 4).clamp(0, 100).round());
      return;
    }
    setState(_next);
  }

  void _tapEarly() {
    if (visible) return;
    setState(() {
      hint = 'Too early! Wait for the circle';
      times.add(700); // penalty
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text(widget.title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      Text('$hint  ·  ${round + 1}/$rounds', style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
      const SizedBox(height: 12),
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _tapEarly,
            child: Stack(children: [
              if (visible)
                Positioned(
                  left: pos.dx * (box.maxWidth - 90),
                  top: pos.dy * (box.maxHeight - 90),
                  child: GestureDetector(
                    onTap: _tapCircle,
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: const BoxDecoration(color: AppColors.star, shape: BoxShape.circle),
                    ),
                  ),
                ),
            ]),
          );
        }),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- 30-second games

abstract class _TimedGameState<T extends StatefulWidget> extends State<T> {
  int secondsLeft = 30;
  int score = 0;
  Timer? _clock;
  void Function(int) get onDone;

  @override
  void initState() {
    super.initState();
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => secondsLeft--);
      if (secondsLeft <= 0) {
        _clock?.cancel();
        onDone(score < 0 ? 0 : score);
      }
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    super.dispose();
  }

  Widget header(String title, String sub) => Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800)),
          Text('${secondsLeft}s', style: const TextStyle(color: AppColors.star, fontSize: 22, fontWeight: FontWeight.w800)),
        ]),
        const SizedBox(height: 4),
        Align(alignment: Alignment.centerLeft, child: Text(sub, style: TextStyle(color: Colors.white.withValues(alpha: 0.8)))),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: Text('Score: $score', style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
        ),
      ]);
}

/// Color Trap (Stroop): tap the INK colour, not the word.
class ColorTrapGame extends StatefulWidget {
  const ColorTrapGame({super.key, required this.onDone, required this.hinglish});
  final void Function(int) onDone;
  final bool hinglish;
  @override
  State<ColorTrapGame> createState() => _ColorTrapState();
}

class _ColorTrapState extends _TimedGameState<ColorTrapGame> {
  static const colors = [Color(0xFFE5484D), Color(0xFF2F80ED), Color(0xFF1FA971), Color(0xFFF5B400)];
  static const en = ['RED', 'BLUE', 'GREEN', 'YELLOW'];
  static const hi = ['LAAL', 'NEELA', 'HARA', 'PEELA'];
  int word = 0, ink = 1;
  Color? flash;

  @override
  void Function(int) get onDone => widget.onDone;

  @override
  void initState() {
    super.initState();
    _roll();
  }

  void _roll() {
    word = _rng.nextInt(4);
    ink = (word + 1 + _rng.nextInt(3)) % 4; // always different from the word
  }

  void _pick(int i) {
    final ok = i == ink;
    HapticFeedback.selectionClick();
    setState(() {
      score += ok ? 1 : -1;
      flash = ok ? AppColors.success : AppColors.danger;
      _roll();
    });
    Future.delayed(const Duration(milliseconds: 150), () {
      if (mounted) setState(() => flash = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final words = widget.hinglish ? hi : en;
    return Column(children: [
      header('Color Trap', widget.hinglish ? 'Shabd nahi, uska RANG dabao' : 'Tap the INK colour, not the word'),
      Expanded(
        child: Center(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 18),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.96),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: flash ?? Colors.transparent, width: 6),
            ),
            child: Text(words[word], style: TextStyle(color: colors[ink], fontSize: 56, fontWeight: FontWeight.w900)),
          ),
        ),
      ),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.4,
        children: [
          for (var i = 0; i < 4; i++)
            Material(
              color: colors[i],
              borderRadius: BorderRadius.circular(18),
              child: InkWell(borderRadius: BorderRadius.circular(18), onTap: () => _pick(i)),
            ),
        ],
      ),
    ]);
  }
}

/// Reflex Tap: tap as many glowing targets as you can.
class ReflexTapGame extends StatefulWidget {
  const ReflexTapGame({super.key, required this.onDone, required this.kid});
  final void Function(int) onDone;
  final bool kid;
  @override
  State<ReflexTapGame> createState() => _ReflexTapState();
}

class _ReflexTapState extends _TimedGameState<ReflexTapGame> {
  Offset pos = const Offset(.5, .5);
  @override
  void Function(int) get onDone => widget.onDone;

  void _hit() {
    HapticFeedback.selectionClick();
    setState(() {
      score++;
      pos = Offset(_rng.nextDouble(), _rng.nextDouble());
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.kid ? 96.0 : (72 - math.min(score, 30)).toDouble(); // gets smaller for adults
    return Column(children: [
      header('Reflex Tap', 'Tap the glowing circles!'),
      Expanded(
        child: LayoutBuilder(
          builder: (context, box) => Stack(children: [
            Positioned(
              left: pos.dx * (box.maxWidth - size),
              top: pos.dy * (box.maxHeight - size),
              child: GestureDetector(
                onTap: _hit,
                child: Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.star,
                    boxShadow: [BoxShadow(color: AppColors.star.withValues(alpha: 0.6), blurRadius: 24, spreadRadius: 4)],
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }
}

/// Maths Rush: pick the right answer quickly.
class MathsRushGame extends StatefulWidget {
  const MathsRushGame({super.key, required this.onDone, required this.kid});
  final void Function(int) onDone;
  final bool kid;
  @override
  State<MathsRushGame> createState() => _MathsRushState();
}

class _MathsRushState extends _TimedGameState<MathsRushGame> {
  late String q;
  late int answer;
  late List<int> options;
  @override
  void Function(int) get onDone => widget.onDone;

  @override
  void initState() {
    super.initState();
    _roll();
  }

  void _roll() {
    final kind = _rng.nextInt(widget.kid ? 2 : 3);
    if (kind == 0) {
      final a = 3 + _rng.nextInt(widget.kid ? 15 : 60), b = 2 + _rng.nextInt(widget.kid ? 10 : 40);
      q = '$a + $b';
      answer = a + b;
    } else if (kind == 1) {
      final a = 10 + _rng.nextInt(widget.kid ? 15 : 80), b = 1 + _rng.nextInt(widget.kid ? 9 : 30);
      final hi = math.max(a, b), lo = math.min(a, b);
      q = '$hi − $lo';
      answer = hi - lo;
    } else {
      final a = 3 + _rng.nextInt(10), b = 3 + _rng.nextInt(10);
      q = '$a × $b';
      answer = a * b;
    }
    final set = <int>{answer};
    while (set.length < 4) {
      final d = answer + (_rng.nextInt(11) - 5);
      if (d >= 0) set.add(d);
    }
    options = set.toList()..shuffle(_rng);
  }

  void _pick(int v) {
    HapticFeedback.selectionClick();
    setState(() {
      score += v == answer ? 1 : -1;
      _roll();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      header('Maths Rush', 'Solve as many as you can'),
      Expanded(
        child: Center(
          child: Text(q, style: const TextStyle(color: Colors.white, fontSize: 64, fontWeight: FontWeight.w900)),
        ),
      ),
      GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 2.4,
        children: [
          for (final o in options)
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppColors.navy),
              onPressed: () => _pick(o),
              child: Text('$o', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            ),
        ],
      ),
    ]);
  }
}

// ---------------------------------------------------------------- the flow

enum _Phase { menu, pre, game, post, shake, result }

/// Full-screen Neend Bhagao flow, opened from the focus screen with Navigator.push.
class NeendBhagaoScreen extends ConsumerStatefulWidget {
  const NeendBhagaoScreen({super.key});
  @override
  ConsumerState<NeendBhagaoScreen> createState() => _NeendBhagaoState();
}

class _NeendBhagaoState extends ConsumerState<NeendBhagaoScreen> {
  _Phase phase = _Phase.menu;
  int before = 0, after = 0, gameScore = 0, gameKind = 0;
  bool viaShake = false;

  Future<void> _finish() async {
    final c = ref.read(appControllerProvider);
    final p = c.profile;
    await c.recordWakeWin(alertness: viaShake ? 0 : after);
    // energy boost for the rest of the session (adults; kids keep their calm sound)
    if (p != null && !p.isChild) {
      c.setSoundOverride(FocusSound.gamma40.name);
    }
    setState(() => phase = _Phase.result);
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final p = c.profile;
    final kid = p?.isChild ?? false;
    final hi = c.helpHinglish;
    Widget body;
    switch (phase) {
      case _Phase.menu:
        body = _menu(kid, hi);
      case _Phase.pre:
        body = ReflexCheck(
          title: hi ? 'Pehle check: kitne jaage ho?' : 'Quick check: how awake are you?',
          onDone: (s) => setState(() {
            before = s;
            gameKind = _rng.nextInt(3);
            phase = _Phase.game;
          }),
        );
      case _Phase.game:
        void done(int s) => setState(() {
              gameScore = s;
              phase = _Phase.post;
            });
        body = switch (gameKind) {
          0 => ColorTrapGame(onDone: done, hinglish: hi),
          1 => ReflexTapGame(onDone: done, kid: kid),
          _ => MathsRushGame(onDone: done, kid: kid),
        };
      case _Phase.post:
        body = ReflexCheck(
          title: hi ? 'Ab dobara check karo!' : 'Check again!',
          onDone: (s) {
            after = s;
            _finish();
          },
        );
      case _Phase.shake:
        body = Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          ShakeCounter(
            target: kid ? 15 : 30,
            label: hi ? 'Phone ko zor se hilao!' : 'Shake the phone hard!',
            onDone: () {
              viaShake = true;
              _finish();
            },
          ),
          const SizedBox(height: 28),
          for (final s in (hi
              ? ['Khade ho jao', 'Haath upar karke stretch', 'Gehri saans lo, 3 baar', 'Paani piyo']
              : ['Stand up', 'Stretch your arms up', 'Take 3 deep breaths', 'Drink some water']))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text('•  $s', style: const TextStyle(color: Colors.white, fontSize: 17)),
            ),
        ]);
      case _Phase.result:
        body = _result(kid, hi, p?.wakeWins ?? 0);
    }
    return PopScope(
      canPop: phase == _Phase.menu || phase == _Phase.result,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF3A1C71), Color(0xFF0E1430)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Padding(padding: const EdgeInsets.all(20), child: body),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _option(IconData icon, String title, String sub, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: Colors.white.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(children: [
                Icon(icon, color: AppColors.star, size: 36),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(sub, style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      );

  Widget _menu(bool kid, bool hi) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close, color: Colors.white)),
      ]),
      const SizedBox(height: 8),
      const Icon(Icons.bedtime_off_rounded, color: AppColors.star, size: 72),
      const SizedBox(height: 12),
      Text('Neend Bhagao', textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900)),
      const SizedBox(height: 6),
      Text(hi ? 'Neend ko 1 minute mein haraao. Timer chalta rahega.' : 'Beat sleepiness in 1 minute. Your timer keeps running.',
          textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
      const SizedBox(height: 28),
      _option(Icons.sports_esports_rounded, hi ? 'Brain game' : 'Brain game',
          hi ? 'Color Trap, Reflex Tap ya Maths Rush + alertness score' : 'Color Trap, Reflex Tap or Maths Rush + alertness score',
          () => setState(() => phase = _Phase.pre)),
      _option(Icons.vibration_rounded, hi ? 'Shake workout' : 'Shake workout',
          hi ? 'Phone ${kid ? 15 : 30} baar hilao, khade hoke stretch' : 'Shake ${kid ? 15 : 30} times, stand and stretch',
          () => setState(() => phase = _Phase.shake)),
      if (!kid)
        _option(Icons.bolt_rounded, hi ? 'Energy sound' : 'Energy sound', 'Gamma 40 Hz (headphones)', () {
          ref.read(appControllerProvider).setSoundOverride(FocusSound.gamma40.name);
          Navigator.pop(context);
        }),
    ]);
  }

  Widget _result(bool kid, bool hi, int wins) {
    final up = after - before;
    return Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Icon(Icons.local_fire_department_rounded, color: AppColors.star, size: 90),
      const SizedBox(height: 12),
      Text(hi ? 'Neend bhaag gayi!' : 'Sleepiness beaten!',
          textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w900)),
      const SizedBox(height: 18),
      if (!viaShake) ...[
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _scoreBox(hi ? 'Pehle' : 'Before', before),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 14), child: Icon(Icons.arrow_forward_rounded, color: Colors.white)),
          _scoreBox(hi ? 'Ab' : 'Now', after),
        ]),
        const SizedBox(height: 10),
        Text(
          up > 0 ? (hi ? 'Alertness +$up 🔥' : 'Alertness +$up 🔥') : (hi ? 'Game score: $gameScore' : 'Game score: $gameScore'),
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.star, fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ],
      const SizedBox(height: 10),
      Text(hi ? 'Neend ko haraya: $wins baar  ·  +2 points' : 'Sleep beaten: $wins times  ·  +2 points',
          textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.85))),
      if (!kid)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(hi ? 'Energy sound ON: Gamma 40 Hz' : 'Energy sound on: Gamma 40 Hz',
              textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
        ),
      const SizedBox(height: 28),
      FilledButton(onPressed: () => Navigator.pop(context), child: Text(hi ? 'Wapas padhai pe' : 'Back to focus')),
    ]);
  }

  Widget _scoreBox(String label, int v) => Container(
        width: 110,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(18)),
        child: Column(children: [
          Text('$v', style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
          Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
        ]),
      );
}

// ---------------------------------------------------------------- awake check

/// "Jaag rahe ho?" — 15 s to tap; otherwise a growing alarm that stops only after shaking the phone.
Future<void> showAwakeCheck(BuildContext context, {required bool kid, required bool hinglish}) {
  return Navigator.of(context).push(PageRouteBuilder(
    opaque: false,
    barrierDismissible: false,
    pageBuilder: (_, __, ___) => _AwakeCheck(kid: kid, hi: hinglish),
  ));
}

class _AwakeCheck extends StatefulWidget {
  const _AwakeCheck({required this.kid, required this.hi});
  final bool kid;
  final bool hi;
  @override
  State<_AwakeCheck> createState() => _AwakeCheckState();
}

class _AwakeCheckState extends State<_AwakeCheck> {
  int left = 15;
  bool ringing = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    HapticFeedback.mediumImpact();
    _t = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => left--);
      if (left <= 0 && !ringing) {
        _t?.cancel();
        setState(() => ringing = true);
        WakeAlarm.instance.start(kid: widget.kid);
      }
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    WakeAlarm.instance.stop();
    super.dispose();
  }

  void _close() {
    WakeAlarm.instance.stop();
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final hi = widget.hi;
    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: Colors.black.withValues(alpha: 0.85),
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ringing
                  ? Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.alarm_rounded, color: AppColors.danger, size: 72),
                      const SizedBox(height: 12),
                      Text(hi ? 'Uth jao!' : 'Wake up!',
                          style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 20),
                      ShakeCounter(
                        target: widget.kid ? 6 : 10,
                        label: hi ? 'Alarm band karne ke liye hilao' : 'Shake to stop the alarm',
                        onDone: _close,
                      ),
                    ])
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(hi ? 'Jaag rahe ho?' : 'Still awake?',
                          style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 10),
                      Text('$left', style: const TextStyle(color: AppColors.star, fontSize: 64, fontWeight: FontWeight.w900)),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: 240,
                        height: 64,
                        child: FilledButton(
                          onPressed: _close,
                          child: Text(hi ? 'Haan, padh raha hoon!' : 'Yes, I\'m focused!', style: const TextStyle(fontSize: 18)),
                        ),
                      ),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}
