import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/database/local_store.dart';
import '../../core/platform/blocker.dart';
import '../models/models.dart';

final appControllerProvider = ChangeNotifierProvider<AppController>((ref) {
  throw UnimplementedError('Overridden in main()');
});

const subjectColors = <int>[
  0xFF5B4BE8, 0xFF2F80ED, 0xFF00A88F, 0xFFF2994A, 0xFFEB5757, 0xFF9B51E0, 0xFF27AE60, 0xFFE2B93B,
];

const knownAppNames = <String, String>{
  'com.instagram.android': 'Instagram',
  'com.facebook.katana': 'Facebook',
  'com.google.android.youtube': 'YouTube',
  'com.whatsapp': 'WhatsApp',
  'com.zhiliaoapp.musically': 'TikTok',
  'com.snapchat.android': 'Snapchat',
  'com.twitter.android': 'X (Twitter)',
  'com.android.chrome': 'Chrome',
  'com.reddit.frontpage': 'Reddit',
  'in.mohalla.sharechat': 'ShareChat',
  'com.netflix.mediaclient': 'Netflix',
  'com.google.android.apps.youtube.kids': 'YouTube Kids',
  'com.google.android.apps.youtube.music': 'YouTube Music',
  'com.instagram.lite': 'Instagram Lite',
  'com.facebook.lite': 'Facebook Lite',
  'in.mohalla.video': 'Moj',
  'com.eterno.shortvideos': 'Josh',
};

/// Websites matching blocked apps, blocked inside browsers too.
const appSites = <String, List<String>>{
  'com.instagram.android': ['instagram.com'],
  'com.instagram.lite': ['instagram.com'],
  'com.facebook.katana': ['facebook.com', 'fb.com'],
  'com.facebook.lite': ['facebook.com', 'fb.com'],
  'com.google.android.youtube': ['youtube.com', 'youtu.be'],
  'com.google.android.apps.youtube.kids': ['youtubekids.com', 'youtube.com', 'youtu.be'],
  'com.google.android.apps.youtube.music': ['music.youtube.com'],
  'com.zhiliaoapp.musically': ['tiktok.com'],
  'com.snapchat.android': ['snapchat.com'],
  'com.twitter.android': ['x.com', 'twitter.com'],
  'com.reddit.frontpage': ['reddit.com'],
  'com.netflix.mediaclient': ['netflix.com'],
  'in.mohalla.sharechat': ['sharechat.com'],
};

/// Default list for a new child profile.
const kidsDefaultBlocked = [
  'com.google.android.youtube',
  'com.google.android.apps.youtube.kids',
  'com.google.android.apps.youtube.music',
  'com.instagram.android',
  'com.facebook.katana',
  'com.zhiliaoapp.musically',
  'com.snapchat.android',
  'in.mohalla.sharechat',
  'in.mohalla.video',
  'com.eterno.shortvideos',
];

/// Single source of truth for the app (MVVM view-model shared by features).
/// Offline-first: every change is saved locally and pushed to the native blocker.
class AppController extends ChangeNotifier {
  AppController({LocalStore? store, Blocker? blocker})
      : _store = store ?? LocalStore(),
        _blocker = blocker ?? Blocker.instance;

  final LocalStore _store;
  final Blocker _blocker;

  bool loaded = false;
  List<Profile> profiles = [];
  String? activeProfileId;
  String? parentPinHash;
  bool darkMode = false;
  List<Goal> goals = [];
  List<Subject> subjects = [];
  List<PlanTask> tasks = [];
  List<FocusSession> sessions = [];
  List<BlockSchedule> schedules = [];
  List<Reward> rewards = [];
  ActiveSession? active;

  // runtime only
  List<InstalledApp> installedApps = [];
  bool appsLoading = false;
  bool permissionGranted = false;
  BlockerHealth health = const BlockerHealth();
  bool keepAlive = true; // Always-on protection (Focus Guard notification)
  bool tourSeen = false;
  String blockEngine = 'accessibility'; // 'accessibility' (strongest) or 'usage' (Bank-safe)
  bool get bankSafe => blockEngine == 'usage';
  bool helpHinglish = true;
  Map<String, Map<String, int>> blockStats = {};
  bool parentUnlocked = false;
  FocusSession? lastFinished;
  String? soundOverride; // FocusSound.name used for the rest of the running session (Neend Bhagao energy boost)

  Blocker get blocker => _blocker;

  // ================================================================ lifecycle

  Future<void> init() async {
    _apply(await _store.load());
    loaded = true;
    // Session finished while the app was closed / phone restarted.
    final a = active;
    if (a != null && !a.isPaused && a.remainingSeconds(DateTime.now()) <= 0) {
      finishSession(completed: true);
    }
    notifyListeners();
    await syncBlocker();
    await refreshPermission();
    await refreshBlockStats();
  }

  void _apply(Map<String, dynamic> j) {
    profiles = _list(j['profiles'], Profile.fromJson);
    activeProfileId = j['activeProfileId'];
    parentPinHash = j['parentPinHash'];
    darkMode = j['darkMode'] ?? false;
    keepAlive = j['keepAlive'] ?? true;
    tourSeen = j['tourSeen'] ?? false;
    blockEngine = j['blockEngine'] ?? 'accessibility';
    helpHinglish = j['helpHinglish'] ?? true;
    goals = _list(j['goals'], Goal.fromJson);
    subjects = _list(j['subjects'], Subject.fromJson);
    tasks = _list(j['tasks'], PlanTask.fromJson);
    sessions = _list(j['sessions'], FocusSession.fromJson);
    schedules = _list(j['schedules'], BlockSchedule.fromJson);
    rewards = _list(j['rewards'], Reward.fromJson);
    try {
      active = j['active'] == null ? null : ActiveSession.fromJson(Map<String, dynamic>.from(j['active'] as Map));
    } catch (_) {
      active = null;
    }
    if (profile == null && profiles.isNotEmpty) activeProfileId = profiles.first.id;
  }

  // ================================================================ backup & restore

  /// Full backup as JSON text (includes the hashed parent PIN so parent controls survive a restore).
  String backupJson() => const JsonEncoder.withIndent(' ').convert({
        'app': 'focuslock',
        'backupVersion': 1,
        'createdAt': DateTime.now().toIso8601String(),
        'data': toJson()..remove('active'),
      });

  String backupFileName() {
    final n = DateTime.now();
    return 'FocusLock-backup-${dayKey(n)}-${n.hour.toString().padLeft(2, '0')}${n.minute.toString().padLeft(2, '0')}.json';
  }

  /// Checks a backup without changing anything. Returns (profiles, sessions, tasks) counts.
  (int, int, int) inspectBackup(String raw) {
    final data = _backupData(raw);
    return ((data['profiles'] as List?)?.length ?? 0, (data['sessions'] as List?)?.length ?? 0, (data['tasks'] as List?)?.length ?? 0);
  }

  Map<String, dynamic> _backupData(String raw) {
    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw const FormatException('This is not a FocusLock backup file.');
    }
    if (decoded is! Map || decoded['app'] != 'focuslock' || decoded['data'] is! Map) {
      throw const FormatException('This is not a FocusLock backup file.');
    }
    final data = Map<String, dynamic>.from(decoded['data'] as Map);
    if (data['profiles'] is! List || (data['profiles'] as List).isEmpty) {
      throw const FormatException('The backup has no profiles.');
    }
    return data;
  }

  /// Replaces all data on this device with the backup. Throws FormatException if invalid.
  Future<void> restoreBackup(String raw) async {
    final data = _backupData(raw);
    _apply(data);
    active = null;
    parentUnlocked = false;
    lastFinished = null;
    await _save(sync: true);
  }

  static List<T> _list<T>(dynamic v, T Function(Map<String, dynamic>) f) {
    if (v is! List) return <T>[];
    final out = <T>[];
    for (final e in v) {
      try {
        out.add(f(Map<String, dynamic>.from(e as Map)));
      } catch (_) {}
    }
    return out;
  }

  Map<String, dynamic> toJson() => {
        'profiles': profiles.map((e) => e.toJson()).toList(),
        'activeProfileId': activeProfileId,
        'parentPinHash': parentPinHash,
        'darkMode': darkMode,
        'keepAlive': keepAlive,
        'tourSeen': tourSeen,
        'blockEngine': blockEngine,
        'helpHinglish': helpHinglish,
        'goals': goals.map((e) => e.toJson()).toList(),
        'subjects': subjects.map((e) => e.toJson()).toList(),
        'tasks': tasks.map((e) => e.toJson()).toList(),
        'sessions': sessions.map((e) => e.toJson()).toList(),
        'schedules': schedules.map((e) => e.toJson()).toList(),
        'rewards': rewards.map((e) => e.toJson()).toList(),
        'active': active?.toJson(),
      };

  Future<void> _save({bool sync = false}) async {
    notifyListeners();
    await _store.save(toJson());
    if (sync) await syncBlocker();
  }

  // ================================================================ profiles & PIN

  Profile? get profile {
    for (final p in profiles) {
      if (p.id == activeProfileId) return p;
    }
    return null;
  }

  bool get onboarded => profile != null;
  UserMode get mode => profile?.mode ?? UserMode.career;
  bool get hasPin => parentPinHash != null;

  String _hash(String pin) => sha256.convert(utf8.encode('focuslock:$pin')).toString();

  bool verifyPin(String pin) {
    final ok = parentPinHash != null && _hash(pin) == parentPinHash;
    if (ok) {
      parentUnlocked = true;
      notifyListeners();
    }
    return ok;
  }

  void lockParent() {
    parentUnlocked = false;
    notifyListeners();
  }

  Future<void> setPin(String pin) async {
    parentPinHash = _hash(pin);
    parentUnlocked = true;
    await _save();
  }

  Future<Profile> createProfile({
    required String name,
    required UserMode mode,
    String grade = '',
    bool starterPlan = true,
  }) async {
    final p = Profile(id: newId(), name: name.trim().isEmpty ? 'Me' : name.trim(), mode: mode, grade: grade);
    if (mode.isChild) {
      p.alwaysBlock = true;
      p.blockedApps = List.of(kidsDefaultBlocked);
      p.defaultMinutes = mode == UserMode.primary ? 15 : 25;
      p.dailyTargetMinutes = mode == UserMode.primary ? 60 : 90;
    }
    profiles.add(p);
    activeProfileId = p.id;
    if (starterPlan) _seed(p);
    await _save(sync: true);
    return p;
  }

  Future<void> switchProfile(String id, {bool keepParentUnlocked = false}) async {
    if (active != null) return; // never switch during a running session
    activeProfileId = id;
    parentUnlocked = keepParentUnlocked && parentUnlocked;
    await _save(sync: true);
  }

  Future<void> updateProfile(void Function(Profile p) change) async {
    final p = profile;
    if (p == null) return;
    change(p);
    await _save(sync: true);
  }

  Future<void> updateProfileById(String id, void Function(Profile p) change) async {
    for (final p in profiles) {
      if (p.id == id) change(p);
    }
    await _save(sync: true);
  }

  Future<void> deleteProfile(String id) async {
    profiles.removeWhere((p) => p.id == id);
    goals.removeWhere((e) => e.profileId == id);
    subjects.removeWhere((e) => e.profileId == id);
    tasks.removeWhere((e) => e.profileId == id);
    sessions.removeWhere((e) => e.profileId == id);
    schedules.removeWhere((e) => e.profileId == id);
    rewards.removeWhere((e) => e.profileId == id);
    if (active?.profileId == id) active = null;
    if (activeProfileId == id) activeProfileId = profiles.isEmpty ? null : profiles.first.id;
    await _save(sync: true);
  }

  Future<void> setDarkMode(bool v) async {
    darkMode = v;
    await _save();
  }

  void _addPoints(int n) {
    final p = profile;
    if (p == null) return;
    p.points = (p.points + n) < 0 ? 0 : p.points + n;
  }

  // ================================================================ scoped data

  String get _pid => activeProfileId ?? '';
  List<Goal> get myGoals => goals.where((g) => g.profileId == _pid && !g.archived).toList();
  List<Subject> get mySubjects => subjects.where((s) => s.profileId == _pid).toList();
  List<PlanTask> get myTasks => tasks.where((t) => t.profileId == _pid).toList();
  List<FocusSession> get mySessions => sessions.where((s) => s.profileId == _pid).toList();
  List<BlockSchedule> get mySchedules => schedules.where((s) => s.profileId == _pid).toList();
  List<Reward> get myRewards => rewards.where((r) => r.profileId == _pid).toList();

  Subject? subjectById(String? id) {
    if (id == null) return null;
    for (final s in subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  Goal? goalById(String? id) {
    if (id == null) return null;
    for (final g in goals) {
      if (g.id == id) return g;
    }
    return null;
  }

  List<Subject> subjectsOfGoal(String goalId) => mySubjects.where((s) => s.goalId == goalId).toList();

  double goalProgress(String goalId) {
    final subs = subjectsOfGoal(goalId);
    final total = subs.fold<int>(0, (a, s) => a + s.topics.length);
    if (total == 0) return 0;
    final done = subs.fold<int>(0, (a, s) => a + s.doneCount);
    return done / total;
  }

  // ================================================================ goals / subjects / topics

  Future<Goal> addGoal(String title, GoalKind kind, String? targetDate) async {
    final g = Goal(id: newId(), profileId: _pid, title: title.trim(), kind: kind, targetDate: targetDate);
    goals.add(g);
    await _save();
    return g;
  }

  Future<void> updateGoal(Goal g) => _save();

  Future<void> deleteGoal(String id) async {
    goals.removeWhere((g) => g.id == id);
    for (final s in subjects) {
      if (s.goalId == id) s.goalId = null;
    }
    await _save();
  }

  Future<Subject> addSubject(String name, {String? goalId, int dailyMinutes = 30}) async {
    final s = Subject(
      id: newId(),
      profileId: _pid,
      name: name.trim(),
      goalId: goalId,
      dailyMinutes: dailyMinutes,
      color: subjectColors[mySubjects.length % subjectColors.length],
    );
    subjects.add(s);
    await _save();
    return s;
  }

  Future<void> saveSubject(Subject s) => _save();

  Future<void> deleteSubject(String id) async {
    subjects.removeWhere((s) => s.id == id);
    for (final t in tasks) {
      if (t.subjectId == id) t.subjectId = null;
    }
    await _save();
  }

  Future<void> addTopic(String subjectId, String name, {int estMinutes = 45, String? targetDate}) async {
    final s = subjectById(subjectId);
    if (s == null || name.trim().isEmpty) return;
    s.topics.add(Topic(id: newId(), name: name.trim(), estMinutes: estMinutes, targetDate: targetDate));
    await _save();
  }

  Future<void> toggleTopic(String subjectId, String topicId) async {
    final s = subjectById(subjectId);
    if (s == null) return;
    for (final t in s.topics) {
      if (t.id == topicId) {
        t.done = !t.done;
        if (t.done) {
          _addPoints(2);
          t.revisionDate ??= dayKey(DateTime.now().add(const Duration(days: 7)));
        } else {
          _addPoints(-2);
        }
      }
    }
    await _save();
  }

  Future<void> deleteTopic(String subjectId, String topicId) async {
    subjectById(subjectId)?.topics.removeWhere((t) => t.id == topicId);
    await _save();
  }

  // ================================================================ tasks / homework / planner

  List<PlanTask> tasksOn(DateTime d) {
    final k = dayKey(d);
    return myTasks.where((t) => t.date == k).toList()..sort((a, b) => a.done == b.done ? 0 : (a.done ? 1 : -1));
  }

  List<PlanTask> get overdueTasks {
    final today = dayKey(DateTime.now());
    return myTasks.where((t) => !t.done && t.date.compareTo(today) < 0).toList();
  }

  List<PlanTask> get homework => myTasks.where((t) => t.kind == TaskKind.homework).toList()
    ..sort((a, b) => a.done != b.done ? (a.done ? 1 : -1) : a.date.compareTo(b.date));

  Future<PlanTask> addTask({
    required String title,
    required DateTime date,
    int minutes = 30,
    TaskKind kind = TaskKind.study,
    String? subjectId,
    String? topicId,
  }) async {
    final t = PlanTask(
      id: newId(),
      profileId: _pid,
      title: title.trim(),
      date: dayKey(date),
      minutes: minutes,
      kind: kind,
      subjectId: subjectId,
      topicId: topicId,
    );
    tasks.add(t);
    await _save();
    return t;
  }

  Future<void> toggleTask(String id) async {
    for (final t in tasks) {
      if (t.id != id) continue;
      t.done = !t.done;
      final pts = (t.kind == TaskKind.homework && (profile?.isChild ?? false)) ? 3 : 1;
      _addPoints(t.done ? pts : -pts);
      // finishing a planned topic marks the topic done as well
      if (t.done && t.topicId != null && t.kind != TaskKind.revision) {
        final s = subjectById(t.subjectId);
        if (s != null) {
          for (final tp in s.topics) {
            if (tp.id == t.topicId && !tp.done) {
              tp.done = true;
              tp.revisionDate ??= dayKey(DateTime.now().add(const Duration(days: 7)));
            }
          }
        }
      }
    }
    await _save();
  }

  Future<void> saveTask(PlanTask t) => _save();

  Future<void> deleteTask(String id) async {
    tasks.removeWhere((t) => t.id == id);
    await _save();
  }

  Future<void> rescheduleTask(String id, DateTime to) async {
    for (final t in tasks) {
      if (t.id == id) t.date = dayKey(to);
    }
    await _save();
  }

  Future<int> moveOverdueToToday() async {
    final list = overdueTasks;
    final today = dayKey(DateTime.now());
    for (final t in list) {
      t.date = today;
    }
    await _save();
    return list.length;
  }

  /// One task per subject for today, using the subject's daily minutes and next pending topic.
  Future<int> generateToday() async {
    final today = DateTime.now();
    final existing = tasksOn(today);
    var added = 0;
    for (final s in mySubjects) {
      if (existing.any((t) => t.subjectId == s.id)) continue;
      Topic? next;
      for (final tp in s.topics) {
        if (!tp.done) {
          next = tp;
          break;
        }
      }
      tasks.add(PlanTask(
        id: newId(),
        profileId: _pid,
        title: next == null ? s.name : '${s.name} – ${next.name}',
        date: dayKey(today),
        minutes: s.dailyMinutes,
        kind: profile?.isChild == true ? TaskKind.homework : TaskKind.study,
        subjectId: s.id,
        topicId: next?.id,
      ));
      added++;
    }
    await _save();
    return added;
  }

  /// Smart offline planner: spreads pending topics of a goal (or all subjects) over the days
  /// until the goal's target date (or [days]), within the profile's daily target,
  /// and adds revision tasks for finished topics. Topics already planned are skipped.
  Future<int> generatePlan({String? goalId, int days = 14}) async {
    final p = profile;
    if (p == null) return 0;
    final now = dateOnly(DateTime.now());
    final g = goalById(goalId);
    var span = days;
    final left = g?.daysLeft(now);
    if (left != null && left > 0) span = left;
    if (span > 120) span = 120;

    final subs = goalId == null ? mySubjects : subjectsOfGoal(goalId);
    final plannedTopicIds = myTasks.where((t) => !t.done && t.topicId != null).map((t) => t.topicId).toSet();

    // Round-robin across subjects so every subject moves forward.
    final queues = <List<(Subject, Topic)>>[];
    for (final s in subs) {
      final q = s.topics.where((t) => !t.done && !plannedTopicIds.contains(t.id)).map((t) => (s, t)).toList();
      if (q.isNotEmpty) queues.add(q);
    }
    final ordered = <(Subject, Topic)>[];
    var i = 0;
    while (queues.any((q) => q.isNotEmpty)) {
      final q = queues[i % queues.length];
      if (q.isNotEmpty) ordered.add(q.removeAt(0));
      i++;
    }

    final budget = p.dailyTargetMinutes <= 0 ? 120 : p.dailyTargetMinutes;
    var day = 0;
    var used = myTasks.where((t) => t.date == dayKey(now) && !t.done).fold<int>(0, (a, t) => a + t.minutes);
    var added = 0;
    for (final (s, t) in ordered) {
      if (used + t.estMinutes > budget && used > 0) {
        day++;
        used = 0;
      }
      if (day >= span) break;
      final date = now.add(Duration(days: day));
      tasks.add(PlanTask(
        id: newId(),
        profileId: _pid,
        title: '${s.name} – ${t.name}',
        date: dayKey(date),
        minutes: t.estMinutes,
        kind: p.isChild ? TaskKind.homework : TaskKind.study,
        subjectId: s.id,
        topicId: t.id,
      ));
      t.targetDate ??= dayKey(date);
      used += t.estMinutes;
      added++;
    }

    // Revision for finished topics whose revision day falls in the window.
    final end = now.add(Duration(days: span));
    for (final s in subs) {
      for (final t in s.topics) {
        final r = parseDay(t.revisionDate);
        if (!t.done || r == null) continue;
        if (r.isAfter(end)) continue;
        final already = myTasks.any((x) => x.topicId == t.id && x.kind == TaskKind.revision && !x.done);
        if (already) continue;
        final when = r.isBefore(now) ? now : r;
        tasks.add(PlanTask(
          id: newId(),
          profileId: _pid,
          title: 'Revise: ${s.name} – ${t.name}',
          date: dayKey(when),
          minutes: 20,
          kind: TaskKind.revision,
          subjectId: s.id,
          topicId: t.id,
        ));
        added++;
      }
    }
    await _save();
    return added;
  }

  // ================================================================ schedules

  Future<void> addSchedule(BlockSchedule s) async {
    s.profileId = _pid;
    schedules.add(s);
    await _save(sync: true);
  }

  Future<void> saveSchedule(BlockSchedule s) => _save(sync: true);

  Future<void> deleteSchedule(String id) async {
    schedules.removeWhere((s) => s.id == id);
    await _save(sync: true);
  }

  BlockSchedule? get activeSchedule {
    final now = DateTime.now();
    for (final s in mySchedules) {
      if (s.isActiveAt(now)) return s;
    }
    return null;
  }

  // ================================================================ rewards

  Future<void> addReward(String title, int cost) async {
    rewards.add(Reward(id: newId(), profileId: _pid, title: title.trim(), cost: cost));
    await _save();
  }

  Future<void> deleteReward(String id) async {
    rewards.removeWhere((r) => r.id == id);
    await _save();
  }

  Future<bool> redeemReward(String id) async {
    final p = profile;
    if (p == null) return false;
    for (final r in rewards) {
      if (r.id == id && p.points >= r.cost) {
        p.points -= r.cost;
        r.redeemedCount++;
        await _save();
        return true;
      }
    }
    return false;
  }

  // ================================================================ focus session engine

  bool get hasActive => active != null;
  bool get canEndEarly => !(profile?.effectiveStrict ?? false);
  bool get canPause => !(profile?.effectiveStrict ?? false); // kids get automatic breaks instead

  Future<void> startSession({
    required int minutes,
    SessionType type = SessionType.study,
    String? subjectId,
    String? label,
  }) async {
    if (active != null || profile == null) return;
    active = ActiveSession(
      profileId: _pid,
      startAt: DateTime.now(),
      plannedMinutes: minutes < 1 ? 1 : minutes,
      type: type,
      subjectId: subjectId,
      label: label,
    );
    lastFinished = null;
    await _save(sync: true);
  }

  Future<void> pauseSession() async {
    final a = active;
    if (a == null || a.isPaused) return;
    a.pausedAt = DateTime.now();
    await _save(sync: true);
  }

  Future<void> resumeSession() async {
    final a = active;
    if (a == null || !a.isPaused) return;
    a.pausedSeconds = a.pausedSecondsAt(DateTime.now());
    a.pausedAt = null;
    await _save(sync: true);
  }

  /// Ends the session and records it. [completed] = false means it was ended early.
  FocusSession? finishSession({required bool completed}) {
    final a = active;
    if (a == null) return null;
    final now = DateTime.now();
    final focusedMin = completed ? a.plannedMinutes : (a.focusedSeconds(now) / 60).floor();
    final s = FocusSession(
      id: newId(),
      profileId: a.profileId,
      start: a.startAt,
      plannedMinutes: a.plannedMinutes,
      minutes: focusedMin,
      type: a.type,
      subjectId: a.subjectId,
      label: a.label,
      completed: completed,
    );
    sessions.add(s);
    // focus points: 1 per 5 focused minutes, +5 bonus for finishing
    for (final p in profiles) {
      if (p.id == a.profileId) {
        p.points += focusedMin ~/ 5 + (completed ? 5 : 0);
      }
    }
    active = null;
    lastFinished = s;
    soundOverride = null;
    _save(sync: true);
    return s;
  }

  // ================================================================ native blocker

  Future<void> syncBlocker() async {
    final p = profile;
    if (p == null) {
      await _blocker.saveConfig({'sessionEnd': 0, 'sessionApps': [], 'schedules': []});
      return;
    }
    final now = DateTime.now();
    var sessionEnd = 0;
    final a = active;
    if (a != null && a.profileId == p.id) {
      if (!a.isPaused) {
        sessionEnd = a.endAt(now).millisecondsSinceEpoch;
      } else if (p.isChild) {
        // child breaks keep apps blocked (max 2h in case the session is abandoned)
        sessionEnd = now.add(const Duration(hours: 2)).millisecondsSinceEpoch;
      }
    }
    await _blocker.saveConfig({
      'sessionEnd': sessionEnd,
      'sessionApps': p.blockedApps,
      'schedules': mySchedules
          .where((s) => s.enabled)
          .map((s) => {
                'enabled': true,
                'days': s.days,
                'startMin': s.startMin,
                'endMin': s.endMin,
                'apps': p.blockedApps,
              })
          .toList(),
      'strict': p.effectiveStrict || p.alwaysBlock,
      'blockReels': p.blockReels,
      'keepAlive': keepAlive || p.alwaysBlock,
      'alwaysApps': p.alwaysBlock ? p.blockedApps : <String>[],
      'freeUntil': p.freeUntil,
      'blockSettings': p.isChild && p.blockPhoneSettings,
      'engine': blockEngine,
      'sites': p.blockSites ? {for (final a in p.blockedApps) ...?appSites[a]}.toList() : <String>[],
    });
  }

  Future<void> refreshPermission() async {
    final h = await _blocker.health();
    final v = bankSafe ? h.bankSafeReady : await _blocker.isPermissionGranted();
    final changed = v != permissionGranted ||
        h.running != health.running ||
        h.enabled != health.enabled ||
        h.batteryUnrestricted != health.batteryUnrestricted ||
        h.notificationsAllowed != health.notificationsAllowed ||
        h.usageAccess != health.usageAccess ||
        h.overlay != health.overlay;
    permissionGranted = v;
    health = h;
    if (changed) notifyListeners();
  }

  Future<void> markTourSeen() async {
    tourSeen = true;
    await _save();
  }

  Future<void> setHelpHinglish(bool v) async {
    helpHinglish = v;
    await _save();
  }

  /// Records a "Neend Bhagao" win and the best alertness score.
  Future<void> recordWakeWin({int alertness = 0}) async {
    final p = profile;
    if (p == null) return;
    p.wakeWins++;
    if (alertness > p.bestAlertness) p.bestAlertness = alertness;
    _addPoints(2);
    await _save();
  }

  void setSoundOverride(String? name) {
    soundOverride = name;
    notifyListeners();
  }

  /// Parent grants free time: always-block and schedules pause until then.
  Future<void> grantFreeTime(String profileId, int minutes) async {
    for (final p in profiles) {
      if (p.id == profileId) {
        p.freeUntil = minutes <= 0 ? 0 : DateTime.now().add(Duration(minutes: minutes)).millisecondsSinceEpoch;
      }
    }
    await _save(sync: true);
  }

  /// True when the current profile's apps are locked right now (outside sessions).
  bool get appsLockedNow {
    final p = profile;
    if (p == null) return false;
    if (p.freeTimeEnds != null) return false;
    return p.alwaysBlock || activeSchedule != null;
  }

  Future<void> setBlockEngine(String v) async {
    blockEngine = v;
    await _save(sync: true);
    await refreshPermission();
  }

  /// Blocker stopped by the phone (only meaningful for the Accessibility engine).
  bool get blockerKilled => !bankSafe && health.killed;

  Future<void> setKeepAlive(bool v) async {
    keepAlive = v;
    await _save(sync: true);
  }

  Future<void> loadInstalledApps({bool force = false}) async {
    if (appsLoading || (installedApps.isNotEmpty && !force)) return;
    appsLoading = true;
    notifyListeners();
    installedApps = await _blocker.installedApps();
    appsLoading = false;
    notifyListeners();
  }

  Future<void> refreshBlockStats() async {
    blockStats = await _blocker.blockStats();
    notifyListeners();
  }

  String appName(String pkg) {
    if (pkg.startsWith('site:')) return pkg.substring(5);
    final base = pkg.split('#').first;
    for (final a in installedApps) {
      if (a.package == base) return a.name;
    }
    return knownAppNames[base] ?? base;
  }

  InstalledApp? appInfo(String pkg) {
    for (final a in installedApps) {
      if (a.package == pkg) return a;
    }
    return null;
  }

  Future<void> setBlockedApps(List<String> pkgs, {String? profileId}) async {
    for (final p in profiles) {
      if (p.id == (profileId ?? _pid)) p.blockedApps = List.of(pkgs);
    }
    await _save(sync: true);
  }

  // ================================================================ statistics

  List<FocusSession> sessionsOn(DateTime d) {
    final k = dayKey(d);
    return mySessions.where((s) => dayKey(s.start) == k).toList();
  }

  int minutesOn(DateTime d) => sessionsOn(d).fold<int>(0, (a, s) => a + s.minutes);

  int get todayMinutes => minutesOn(DateTime.now());
  int get totalMinutes => mySessions.fold<int>(0, (a, s) => a + s.minutes);
  int get totalSessions => mySessions.length;
  int get completedSessions => mySessions.where((s) => s.completed).length;

  /// Minutes for the last [n] days, oldest first (last item = today).
  List<int> lastDays(int n) {
    final now = DateTime.now();
    return List.generate(n, (i) => minutesOn(now.subtract(Duration(days: n - 1 - i))));
  }

  int interruptedInLast(int days) {
    final from = dateOnly(DateTime.now()).subtract(Duration(days: days - 1));
    return mySessions.where((s) => !s.completed && !s.start.isBefore(from)).length;
  }

  int get streak {
    var d = dateOnly(DateTime.now());
    if (minutesOn(d) == 0) d = d.subtract(const Duration(days: 1)); // today not started yet
    var n = 0;
    while (minutesOn(d) > 0) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// % of planned tasks completed in the last 7 days (incl. today).
  double get weeklyTaskCompletion {
    final from = dayKey(DateTime.now().subtract(const Duration(days: 6)));
    final to = dayKey(DateTime.now());
    final list = myTasks.where((t) => t.date.compareTo(from) >= 0 && t.date.compareTo(to) <= 0).toList();
    if (list.isEmpty) return 0;
    return list.where((t) => t.done).length / list.length;
  }

  /// Change vs previous week, in %. null when there is no previous data.
  int? get weeklyImprovement {
    final d = lastDays(14);
    final prev = d.sublist(0, 7).fold<int>(0, (a, b) => a + b);
    final cur = d.sublist(7).fold<int>(0, (a, b) => a + b);
    if (prev == 0) return null;
    return (((cur - prev) / prev) * 100).round();
  }

  String? get mostProductiveDay {
    final totals = List<int>.filled(7, 0);
    final from = DateTime.now().subtract(const Duration(days: 28));
    for (final s in mySessions) {
      if (s.start.isAfter(from)) totals[s.start.weekday - 1] += s.minutes;
    }
    var best = -1;
    for (var i = 0; i < 7; i++) {
      if (totals[i] > 0 && (best < 0 || totals[i] > totals[best])) best = i;
    }
    if (best < 0) return null;
    return const ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'][best];
  }

  int blockedOn(DateTime d) => (blockStats[dayKey(d)] ?? const {}).values.fold<int>(0, (a, b) => a + b);

  int blockedInLast(int days) {
    var n = 0;
    for (var i = 0; i < days; i++) {
      n += blockedOn(DateTime.now().subtract(Duration(days: i)));
    }
    return n;
  }

  /// package -> attempts in the last [days] days, highest first.
  List<MapEntry<String, int>> topBlocked(int days) {
    final totals = <String, int>{};
    for (var i = 0; i < days; i++) {
      final m = blockStats[dayKey(DateTime.now().subtract(Duration(days: i)))] ?? const {};
      m.forEach((k, v) => totals[k] = (totals[k] ?? 0) + v);
    }
    final list = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return list;
  }

  List<Achievement> get badges {
    final hours = totalMinutes / 60;
    final hwDone = myTasks.where((t) => t.kind == TaskKind.homework && t.done).length;
    final recent = mySessions.where((s) => s.start.isAfter(DateTime.now().subtract(const Duration(days: 7)))).toList();
    final cleanWeek = recent.length >= 10 && recent.every((s) => s.completed);
    final subjectDone = mySubjects.any((s) => s.topics.isNotEmpty && s.progress >= 1);
    final nightSessions = mySessions.where((s) => s.completed && (s.start.hour >= 22 || s.start.hour < 4)).length;
    double r(num v, num max) => v >= max ? 1 : v / max;
    return [
      Achievement('first', 'First Focus Session', 'Complete your first session', totalSessions >= 1, r(totalSessions, 1)),
      Achievement('streak5', '5-Day Study Streak', 'Focus 5 days in a row', streak >= 5, r(streak, 5)),
      Achievement('hours10', '10 Hours of Learning', 'Reach 10 focused hours', hours >= 10, r(hours, 10)),
      Achievement('sessions50', '50 Sessions', 'Complete 50 sessions', completedSessions >= 50, r(completedSessions, 50)),
      Achievement('clean', 'Distraction-Free Champion', '10+ sessions this week, none ended early', cleanWeek,
          cleanWeek ? 1 : r(recent.where((s) => s.completed).length, 10) * (recent.every((s) => s.completed) ? 1 : 0.5)),
      Achievement('homework', 'Homework Hero', 'Finish 20 homework tasks', hwDone >= 20, r(hwDone, 20)),
      Achievement('subject', 'Subject Master', 'Finish every topic of a subject', subjectDone, subjectDone ? 1 : 0),
      Achievement('sleep', 'Sleep Slayer', 'Beat sleepiness 10 times with Neend Bhagao', (profile?.wakeWins ?? 0) >= 10,
          r(profile?.wakeWins ?? 0, 10)),
      Achievement('owl', 'Night Owl Warrior', 'Complete 5 sessions after 10 PM', nightSessions >= 5, r(nightSessions, 5)),
    ];
  }

  // ================================================================ privacy: export / delete

  String exportJson() => const JsonEncoder.withIndent('  ').convert(toJson()..remove('parentPinHash'));

  Future<void> deleteAllData() async {
    await _store.clear();
    profiles = [];
    activeProfileId = null;
    parentPinHash = null;
    goals = [];
    subjects = [];
    tasks = [];
    sessions = [];
    schedules = [];
    rewards = [];
    active = null;
    parentUnlocked = false;
    notifyListeners();
    await syncBlocker();
  }

  // ================================================================ starter plans

  void _seed(Profile p) {
    final pid = p.id;
    final today = DateTime.now();
    switch (p.mode) {
      case UserMode.career:
        final g = Goal(
          id: newId(),
          profileId: pid,
          title: 'Prepare for .NET Technical Architect Interview',
          kind: GoalKind.interview,
          targetDate: dayKey(today.add(const Duration(days: 45))),
        );
        goals.add(g);
        final plan = <String, (int, List<String>)>{
          'C#': (45, ['Async/await & Tasks', 'Generics & Delegates', 'LINQ internals', 'Memory & GC']),
          'ASP.NET Core': (45, ['Middleware pipeline', 'Dependency injection', 'Auth & JWT', 'Minimal APIs']),
          'Azure': (30, ['AKS basics', 'Key Vault', 'Service Bus vs Queues', 'App Service']),
          'Microservices': (30, ['API Gateway', 'Saga pattern', 'CQRS with MediatR', 'Resilience (Polly)']),
          'Coding practice': (30, ['Arrays & Strings', 'HashMaps', 'Trees', 'Dynamic programming']),
        };
        var c = 0;
        plan.forEach((name, v) {
          subjects.add(Subject(
            id: newId(),
            profileId: pid,
            goalId: g.id,
            name: name,
            dailyMinutes: v.$1,
            color: subjectColors[c++ % subjectColors.length],
            topics: v.$2.map((t) => Topic(id: newId(), name: t, estMinutes: v.$1)).toList(),
          ));
        });
        schedules.add(BlockSchedule(
            id: newId(), profileId: pid, name: 'Morning prep', days: [1, 2, 3, 4, 5, 6], startMin: 360, endMin: 480));
      case UserMode.primary:
      case UserMode.middle:
        final names = p.mode == UserMode.primary
            ? ['Maths', 'English', 'Reading', 'Science']
            : ['Maths', 'Science', 'English', 'Social Studies'];
        for (var i = 0; i < names.length; i++) {
          subjects.add(Subject(
            id: newId(),
            profileId: pid,
            name: names[i],
            dailyMinutes: p.mode == UserMode.primary ? 15 : 30,
            color: subjectColors[i % subjectColors.length],
          ));
        }
        rewards.add(Reward(id: newId(), profileId: pid, title: '30 min cartoon time', cost: 15));
        rewards.add(Reward(id: newId(), profileId: pid, title: 'Pick the weekend outing', cost: 50));
        schedules.add(BlockSchedule(
            id: newId(), profileId: pid, name: 'Study time', days: [1, 2, 3, 4, 5, 6], startMin: 1020, endMin: 1140));
      case UserMode.work:
        schedules.add(BlockSchedule(
            id: newId(), profileId: pid, name: 'Deep work', days: [1, 2, 3, 4, 5], startMin: 600, endMin: 750));
    }
  }
}
