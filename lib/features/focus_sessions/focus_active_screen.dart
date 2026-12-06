import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/services/focus_sounds.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/models/models.dart';
import '../../shared/providers/app_controller.dart';
import '../../shared/widgets/widgets.dart';
import '../app_blocking/permission_banner.dart';
import '../wakeup/neend_bhagao.dart';
import 'sound_picker.dart';

/// Full-screen running session. Time is computed from persisted timestamps,
/// so it stays correct after the app is closed or the phone restarts.
class FocusActiveScreen extends ConsumerStatefulWidget {
  const FocusActiveScreen({super.key});
  @override
  ConsumerState<FocusActiveScreen> createState() => _FocusActiveScreenState();
}

class _FocusActiveScreenState extends ConsumerState<FocusActiveScreen> {
  Timer? _timer;
  DateTime? _autoBreakEnds; // kids automatic break
  int? _nextBreakAt; // focused-seconds mark for the next kids break
  bool _finishing = false;
  bool _muted = false;
  int? _nextAwakeAt; // focused-seconds mark for the next "still awake?" check
  bool _checking = false;

  static const _quotes = [
    'Stay focused, you can do it!',
    'Reels can wait. Your goals can\'t.',
    'Small steps every day.',
    'Deep work beats busy work.',
    'One session at a time.',
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncSound());
  }

  @override
  void dispose() {
    _timer?.cancel();
    FocusSoundPlayer.instance.stop();
    super.dispose();
  }

  /// Plays the profile's focus sound while focusing; silent on breaks, when muted and after the session.
  void _syncSound() {
    final c = ref.read(appControllerProvider);
    final p = c.profile;
    final a = c.active;
    final player = FocusSoundPlayer.instance;
    final sound = FocusSound.parse(c.soundOverride ?? p?.focusSound);
    final want = p != null && a != null && !a.isPaused && !_muted && sound != FocusSound.none;
    if (want && (!player.playing || player.current != sound)) {
      player.play(sound, vol: p!.soundVolume);
    } else if (!want && player.playing) {
      player.pause();
    }
  }

  void _maybeAwakeCheck(AppController c) {
    final p = c.profile;
    final a = c.active;
    if (p == null || a == null || !p.awakeCheck || a.isPaused || _checking || !mounted) return;
    if (ModalRoute.of(context)?.isCurrent != true) return; // not over another screen
    final focused = a.focusedSeconds(DateTime.now());
    _nextAwakeAt ??= focused + 480 + math.Random().nextInt(240);
    if (focused < _nextAwakeAt! || a.remainingSeconds(DateTime.now()) < 60) return;
    _checking = true;
    showAwakeCheck(context, kid: p.isChild, hinglish: c.helpHinglish).then((_) {
      _checking = false;
      if (c.active != null) _nextAwakeAt = c.active!.focusedSeconds(DateTime.now()) + 480 + math.Random().nextInt(240);
    });
  }

  Widget _wakeButton(AppController c) {
    final hi = c.helpHinglish;
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: const Color(0xFFFFD36B),
        side: const BorderSide(color: Color(0x66FFD36B)),
      ),
      icon: const Icon(Icons.bedtime_off_rounded),
      label: Text(hi ? 'Neend aa rahi hai? Neend Bhagao' : 'Feeling sleepy? Neend Bhagao'),
      onPressed: () => Navigator.of(context).push(
        MaterialPageRoute(fullscreenDialog: true, builder: (_) => const NeendBhagaoScreen()),
      ),
    );
  }

  Widget _soundControl(AppController c) {
    final p = c.profile!;
    final sound = FocusSound.parse(c.soundOverride ?? p.focusSound);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Column(children: [
        Row(children: [
          Icon(soundIcon(sound), color: Colors.white, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: InkWell(
              onTap: () async {
                final picked = await showSoundPicker(context, ref, sound, keepPlaying: true);
                if (picked != null) {
                  c.setSoundOverride(null);
                  await c.updateProfile((x) => x.focusSound = picked.name);
                  _muted = false;
                  _syncSound();
                }
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  sound == FocusSound.none ? 'Add focus sound' : '${sound.label}${sound.needsHeadphones ? ' · headphones' : ''}',
                  style: const TextStyle(color: Colors.white, fontSize: 14, decoration: TextDecoration.underline),
                ),
              ),
            ),
          ),
          if (sound != FocusSound.none)
            IconButton(
              tooltip: _muted ? 'Unmute' : 'Mute',
              color: Colors.white,
              icon: Icon(_muted ? Icons.volume_off_rounded : Icons.volume_up_rounded),
              onPressed: () {
                setState(() => _muted = !_muted);
                _syncSound();
              },
            ),
        ]),
        if (sound != FocusSound.none && !_muted)
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: const Color(0xFF6FD3FF),
              thumbColor: Colors.white,
              inactiveTrackColor: Colors.white.withValues(alpha: 0.2),
            ),
            child: Slider(
              value: p.soundVolume.clamp(0.0, 1.0).toDouble(),
              onChanged: (v) {
                FocusSoundPlayer.instance.setVolume(v);
                c.updateProfile((x) => x.soundVolume = v);
              },
            ),
          ),
      ]),
    );
  }

  void _tick() {
    final c = ref.read(appControllerProvider);
    final a = c.active;
    final p = c.profile;
    if (a == null || p == null) return;
    final now = DateTime.now();

    if (!a.isPaused && a.remainingSeconds(now) <= 0 && !_finishing) {
      _finishing = true;
      c.finishSession(completed: true);
      return;
    }

    // Kids: automatic short break every studyBlockMinutes (apps stay blocked during the break).
    if (p.isChild && p.studyBlockMinutes > 0 && p.breakMinutes > 0) {
      if (!a.isPaused) {
        final block = p.studyBlockMinutes * 60;
        final focused = a.focusedSeconds(now);
        final remaining = a.remainingSeconds(now);
        _nextBreakAt ??= ((focused ~/ block) + 1) * block;
        if (focused >= _nextBreakAt!) {
          _nextBreakAt = _nextBreakAt! + block;
          if (remaining > 60) {
            _autoBreakEnds = now.add(Duration(minutes: p.breakMinutes));
            c.pauseSession();
          }
        }
      } else {
        final ends = _autoBreakEnds;
        if (ends == null || now.isAfter(ends)) {
          _autoBreakEnds = null;
          c.resumeSession();
        }
      }
    }
    _syncSound();
    _maybeAwakeCheck(c);
    if (mounted) setState(() {});
  }

  Future<void> _endEarly() async {
    final c = ref.read(appControllerProvider);
    if (!c.canEndEarly) {
      toast(context, 'Strict mode is on – the session cannot be stopped.');
      return;
    }
    final ok = await confirm(context, 'End session?', 'This session will be saved as interrupted.', ok: 'End session');
    if (ok) c.finishSession(completed: false);
  }

  String _fmt(int sec) {
    final h = sec ~/ 3600, m = (sec % 3600) ~/ 60, s = sec % 60;
    final mm = m.toString().padLeft(2, '0'), ss = s.toString().padLeft(2, '0');
    return h > 0 ? '$h:$mm:$ss' : '$mm:$ss';
  }

  @override
  Widget build(BuildContext context) {
    final c = ref.watch(appControllerProvider);
    final a = c.active;
    final p = c.profile;
    if (a == null || p == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final now = DateTime.now();
    final remaining = a.remainingSeconds(now);
    final progress = 1 - remaining / (a.plannedMinutes * 60);
    final subject = c.subjectById(a.subjectId);
    final autoBreak = _autoBreakEnds;
    final onBreak = a.isPaused;
    final quote = _quotes[(a.startAt.minute) % _quotes.length];

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1B1F6B), Color(0xFF0E1430)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
          ),
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
                  children: [
                    Text(onBreak ? 'Break time' : 'Focus Mode Active!',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 6),
                    Text(
                      onBreak
                          ? (autoBreak != null
                              ? 'Stretch, drink water. Back in ${_fmt(autoBreak.difference(now).inSeconds.clamp(0, 3600).toInt())}'
                              : 'Session paused')
                          : quote,
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 15),
                    ),
                    const SizedBox(height: 32),
                    Center(
                      child: RingProgress(
                        value: progress,
                        size: 260,
                        color: onBreak ? AppColors.star : const Color(0xFF6FD3FF),
                        track: Colors.white.withValues(alpha: 0.12),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_fmt(remaining),
                              style: const TextStyle(color: Colors.white, fontSize: 58, fontWeight: FontWeight.w700)),
                          Text('Remaining', style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 16)),
                        ]),
                      ),
                    ),
                    const SizedBox(height: 28),
                    _pill(
                      Icons.flag_rounded,
                      [a.type.label, if (subject != null) subject.name, if (a.label != null) a.label!].join(' · '),
                    ),
                    const SizedBox(height: 10),
                    _pill(
                      Icons.lock_rounded,
                      c.blocker.isSupported
                          ? (onBreak && !p.isChild
                              ? 'Apps unblocked during pause'
                              : 'Blocked: ${p.blockedApps.take(3).map(c.appName).join(', ')}${p.blockedApps.length > 3 ? ' +${p.blockedApps.length - 3}' : ''}')
                          : 'Timer only (blocking needs the Android app)',
                    ),
                    if (c.blocker.isSupported && !c.permissionGranted) ...[
                      const SizedBox(height: 10),
                      FilledButton.tonal(
                        onPressed: () => showPermissionGuide(context, ref),
                        child: const Text('Blocking is OFF – enable permission'),
                      ),
                    ],
                    if (p.effectiveStrict) ...[
                      const SizedBox(height: 10),
                      _pill(Icons.shield_rounded, p.isChild ? 'Parent-controlled session' : 'Strict mode ON'),
                    ],
                    const SizedBox(height: 10),
                    _soundControl(c),
                    const SizedBox(height: 10),
                    _wakeButton(c),
                    const SizedBox(height: 28),
                    if (!p.isChild && c.canPause)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: BorderSide(color: Colors.white.withValues(alpha: 0.4)),
                          ),
                          icon: Icon(onBreak ? Icons.play_arrow_rounded : Icons.pause_rounded),
                          label: Text(onBreak ? 'Resume' : 'Pause (take a break)'),
                          onPressed: () => onBreak ? c.resumeSession() : c.pauseSession(),
                        ),
                      ),
                    if (p.isChild && onBreak && autoBreak == null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: FilledButton(onPressed: c.resumeSession, child: const Text('Continue studying')),
                      ),
                    if (c.canEndEarly)
                      FilledButton(
                        style: FilledButton.styleFrom(backgroundColor: const Color(0xFF6C5CFF)),
                        onPressed: _endEarly,
                        child: const Text('End session'),
                      )
                    else if (p.isChild)
                      TextButton(
                        onPressed: () async {
                          if (await requireParentPin(context, ref)) {
                            c.finishSession(completed: false);
                            c.lockParent();
                          }
                        },
                        child: Text('Parent: stop session', style: TextStyle(color: Colors.white.withValues(alpha: 0.7))),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _pill(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
      ),
      child: Row(children: [
        Icon(icon, color: Colors.white, size: 20),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: const TextStyle(color: Colors.white, fontSize: 14))),
      ]),
    );
  }
}
