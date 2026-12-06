// FocusLock data models. Stored locally as JSON (offline-first).
import 'dart:typed_data';

// ---------------------------------------------------------------- helpers

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime? parseDay(String? s) => s == null ? null : DateTime.tryParse(s);

List<String> _strList(dynamic v) => (v as List?)?.map((e) => e.toString()).toList() ?? <String>[];

// ---------------------------------------------------------------- modes

enum UserMode { primary, middle, career, work }

extension UserModeX on UserMode {
  String get label => switch (this) {
        UserMode.primary => 'Primary School',
        UserMode.middle => 'Middle School',
        UserMode.career => 'High School, College & Career',
        UserMode.work => 'Work & Professional',
      };
  String get subtitle => switch (this) {
        UserMode.primary => 'Classes 1–5 · parent managed',
        UserMode.middle => 'Classes 6–8 · parent managed',
        UserMode.career => 'Classes 9–12, college, exams, interviews',
        UserMode.work => 'Deep work, tasks, upskilling',
      };
  bool get isChild => this == UserMode.primary || this == UserMode.middle;
  static UserMode parse(String? s) =>
      UserMode.values.firstWhere((m) => m.name == s, orElse: () => UserMode.career);
}

enum SessionType { study, interview, coding, reading, homework, deepWork, custom }

extension SessionTypeX on SessionType {
  String get label => switch (this) {
        SessionType.study => 'Study',
        SessionType.interview => 'Interview prep',
        SessionType.coding => 'Coding',
        SessionType.reading => 'Reading',
        SessionType.homework => 'Homework',
        SessionType.deepWork => 'Deep work',
        SessionType.custom => 'Custom',
      };
  static SessionType parse(String? s) =>
      SessionType.values.firstWhere((m) => m.name == s, orElse: () => SessionType.study);
}

// ---------------------------------------------------------------- profile

class Profile {
  String id;
  String name;
  UserMode mode;
  String grade; // free text: "Class 4", "B.Tech 2nd year", "Lead Engineer"...
  List<String> blockedApps; // Android package names
  bool strictMode;
  bool blockReels;
  int defaultMinutes;
  int dailyTargetMinutes;
  int points; // focus points (stars for kids)
  int studyBlockMinutes; // automatic break interval (kids)
  int breakMinutes;
  String focusSound; // FocusSound.name, 'none' = silent
  double soundVolume; // 0..1
  bool alwaysBlock; // block the list all day, not only during sessions/schedules (default for kids)
  int freeUntil; // epoch ms – parent-granted free time
  bool blockSites; // also block matching websites in browsers
  bool awakeCheck; // random "are you awake?" checks during sessions
  bool blockPhoneSettings; // child: block the phone's Settings app while apps are locked
  int wakeWins; // times sleepiness was beaten (Neend Bhagao)
  int bestAlertness; // best alertness score 0..100

  Profile({
    required this.id,
    required this.name,
    required this.mode,
    this.grade = '',
    List<String>? blockedApps,
    this.strictMode = false,
    this.blockReels = true,
    this.defaultMinutes = 25,
    this.dailyTargetMinutes = 120,
    this.points = 0,
    this.studyBlockMinutes = 20,
    this.breakMinutes = 5,
    this.focusSound = 'none',
    this.soundVolume = 0.6,
    this.alwaysBlock = false,
    this.freeUntil = 0,
    this.blockSites = true,
    this.awakeCheck = false,
    this.blockPhoneSettings = false,
    this.wakeWins = 0,
    this.bestAlertness = 0,
  }) : blockedApps = blockedApps ??
            ['com.instagram.android', 'com.facebook.katana', 'com.google.android.youtube'];

  bool get isChild => mode.isChild;

  DateTime? get freeTimeEnds {
    if (freeUntil <= DateTime.now().millisecondsSinceEpoch) return null;
    return DateTime.fromMillisecondsSinceEpoch(freeUntil);
  }

  /// Child profiles are always strict: a child cannot end a session or turn blocking off.
  bool get effectiveStrict => strictMode || isChild;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mode': mode.name,
        'grade': grade,
        'blockedApps': blockedApps,
        'strictMode': strictMode,
        'blockReels': blockReels,
        'defaultMinutes': defaultMinutes,
        'dailyTargetMinutes': dailyTargetMinutes,
        'points': points,
        'studyBlockMinutes': studyBlockMinutes,
        'breakMinutes': breakMinutes,
        'focusSound': focusSound,
        'soundVolume': soundVolume,
        'alwaysBlock': alwaysBlock,
        'freeUntil': freeUntil,
        'blockSites': blockSites,
        'awakeCheck': awakeCheck,
        'blockPhoneSettings': blockPhoneSettings,
        'wakeWins': wakeWins,
        'bestAlertness': bestAlertness,
      };

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
        id: j['id'] ?? newId(),
        name: j['name'] ?? 'Me',
        mode: UserModeX.parse(j['mode']),
        grade: j['grade'] ?? '',
        blockedApps: j['blockedApps'] == null ? null : _strList(j['blockedApps']),
        strictMode: j['strictMode'] ?? false,
        blockReels: j['blockReels'] ?? true,
        defaultMinutes: j['defaultMinutes'] ?? 25,
        dailyTargetMinutes: j['dailyTargetMinutes'] ?? 120,
        points: j['points'] ?? 0,
        studyBlockMinutes: j['studyBlockMinutes'] ?? 20,
        breakMinutes: j['breakMinutes'] ?? 5,
        focusSound: j['focusSound'] ?? 'none',
        soundVolume: (j['soundVolume'] as num?)?.toDouble() ?? 0.6,
        alwaysBlock: j['alwaysBlock'] ?? (UserModeX.parse(j['mode']).isChild),
        freeUntil: j['freeUntil'] ?? 0,
        blockSites: j['blockSites'] ?? true,
        awakeCheck: j['awakeCheck'] ?? false,
        blockPhoneSettings: j['blockPhoneSettings'] ?? false,
        wakeWins: j['wakeWins'] ?? 0,
        bestAlertness: j['bestAlertness'] ?? 0,
      );
}

// ---------------------------------------------------------------- study entities

enum GoalKind { exam, interview, certification, homework, work, custom }

extension GoalKindX on GoalKind {
  String get label => switch (this) {
        GoalKind.exam => 'Exam',
        GoalKind.interview => 'Interview',
        GoalKind.certification => 'Certification',
        GoalKind.homework => 'School',
        GoalKind.work => 'Work',
        GoalKind.custom => 'Custom',
      };
}

class Goal {
  String id;
  String profileId;
  String title;
  GoalKind kind;
  String? targetDate; // exam / deadline date yyyy-MM-dd -> countdown
  bool archived;
  Goal({
    required this.id,
    required this.profileId,
    required this.title,
    this.kind = GoalKind.custom,
    this.targetDate,
    this.archived = false,
  });

  int? daysLeft(DateTime now) {
    final t = parseDay(targetDate);
    if (t == null) return null;
    return dateOnly(t).difference(dateOnly(now)).inDays;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'title': title,
        'kind': kind.name,
        'targetDate': targetDate,
        'archived': archived,
      };
  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
        id: j['id'] ?? newId(),
        profileId: j['profileId'] ?? '',
        title: j['title'] ?? '',
        kind: GoalKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => GoalKind.custom),
        targetDate: j['targetDate'],
        archived: j['archived'] ?? false,
      );
}

/// A topic or chapter inside a subject.
class Topic {
  String id;
  String name;
  bool done;
  int estMinutes;
  String? targetDate;
  String? revisionDate;
  Topic({
    required this.id,
    required this.name,
    this.done = false,
    this.estMinutes = 45,
    this.targetDate,
    this.revisionDate,
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'done': done,
        'estMinutes': estMinutes,
        'targetDate': targetDate,
        'revisionDate': revisionDate,
      };
  factory Topic.fromJson(Map<String, dynamic> j) => Topic(
        id: j['id'] ?? newId(),
        name: j['name'] ?? '',
        done: j['done'] ?? false,
        estMinutes: j['estMinutes'] ?? 45,
        targetDate: j['targetDate'],
        revisionDate: j['revisionDate'],
      );
}

class Subject {
  String id;
  String profileId;
  String? goalId;
  String name;
  int color;
  int dailyMinutes;
  List<Topic> topics;
  Subject({
    required this.id,
    required this.profileId,
    required this.name,
    this.goalId,
    this.color = 0xFF5B4BE8,
    this.dailyMinutes = 30,
    List<Topic>? topics,
  }) : topics = topics ?? [];

  int get doneCount => topics.where((t) => t.done).length;
  double get progress => topics.isEmpty ? 0 : doneCount / topics.length;

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'goalId': goalId,
        'name': name,
        'color': color,
        'dailyMinutes': dailyMinutes,
        'topics': topics.map((t) => t.toJson()).toList(),
      };
  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
        id: j['id'] ?? newId(),
        profileId: j['profileId'] ?? '',
        goalId: j['goalId'],
        name: j['name'] ?? '',
        color: j['color'] ?? 0xFF5B4BE8,
        dailyMinutes: j['dailyMinutes'] ?? 30,
        topics: ((j['topics'] as List?) ?? [])
            .map((e) => Topic.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

enum TaskKind { study, coding, homework, revision, mockTest, work, learning, reading }

extension TaskKindX on TaskKind {
  String get label => switch (this) {
        TaskKind.study => 'Study',
        TaskKind.coding => 'Coding practice',
        TaskKind.homework => 'Homework',
        TaskKind.revision => 'Revision',
        TaskKind.mockTest => 'Mock test',
        TaskKind.work => 'Work task',
        TaskKind.learning => 'Learning',
        TaskKind.reading => 'Reading',
      };
}

class PlanTask {
  String id;
  String profileId;
  String title;
  String date; // planned day / due date yyyy-MM-dd
  int minutes;
  bool done;
  TaskKind kind;
  String? subjectId;
  String? topicId;
  int? score; // mock test score (%)
  PlanTask({
    required this.id,
    required this.profileId,
    required this.title,
    required this.date,
    this.minutes = 30,
    this.done = false,
    this.kind = TaskKind.study,
    this.subjectId,
    this.topicId,
    this.score,
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'title': title,
        'date': date,
        'minutes': minutes,
        'done': done,
        'kind': kind.name,
        'subjectId': subjectId,
        'topicId': topicId,
        'score': score,
      };
  factory PlanTask.fromJson(Map<String, dynamic> j) => PlanTask(
        id: j['id'] ?? newId(),
        profileId: j['profileId'] ?? '',
        title: j['title'] ?? '',
        date: j['date'] ?? dayKey(DateTime.now()),
        minutes: j['minutes'] ?? 30,
        done: j['done'] ?? false,
        kind: TaskKind.values.firstWhere((k) => k.name == j['kind'], orElse: () => TaskKind.study),
        subjectId: j['subjectId'],
        topicId: j['topicId'],
        score: j['score'],
      );
}

// ---------------------------------------------------------------- focus

class FocusSession {
  String id;
  String profileId;
  DateTime start;
  int plannedMinutes;
  int minutes; // actually focused
  SessionType type;
  String? subjectId;
  String? label;
  bool completed; // false = interrupted / ended early
  FocusSession({
    required this.id,
    required this.profileId,
    required this.start,
    required this.plannedMinutes,
    required this.minutes,
    required this.type,
    this.subjectId,
    this.label,
    this.completed = true,
  });
  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'start': start.toIso8601String(),
        'plannedMinutes': plannedMinutes,
        'minutes': minutes,
        'type': type.name,
        'subjectId': subjectId,
        'label': label,
        'completed': completed,
      };
  factory FocusSession.fromJson(Map<String, dynamic> j) => FocusSession(
        id: j['id'] ?? newId(),
        profileId: j['profileId'] ?? '',
        start: DateTime.tryParse(j['start'] ?? '') ?? DateTime.now(),
        plannedMinutes: j['plannedMinutes'] ?? (j['minutes'] ?? 0),
        minutes: j['minutes'] ?? 0,
        type: SessionTypeX.parse(j['type']),
        subjectId: j['subjectId'],
        label: j['label'],
        completed: j['completed'] ?? true,
      );
}

/// A running session, persisted with timestamps so it survives restarts and reboots.
class ActiveSession {
  String profileId;
  DateTime startAt;
  int plannedMinutes;
  SessionType type;
  String? subjectId;
  String? label;
  DateTime? pausedAt; // non-null while paused (a break - apps are unblocked)
  int pausedSeconds; // total paused time so far

  ActiveSession({
    required this.profileId,
    required this.startAt,
    required this.plannedMinutes,
    required this.type,
    this.subjectId,
    this.label,
    this.pausedAt,
    this.pausedSeconds = 0,
  });

  bool get isPaused => pausedAt != null;

  int pausedSecondsAt(DateTime now) =>
      pausedSeconds + (pausedAt == null ? 0 : now.difference(pausedAt!).inSeconds);

  /// Seconds actually focused so far.
  int focusedSeconds(DateTime now) {
    final s = now.difference(startAt).inSeconds - pausedSecondsAt(now);
    final max = plannedMinutes * 60;
    if (s < 0) return 0;
    return s > max ? max : s;
  }

  int remainingSeconds(DateTime now) => plannedMinutes * 60 - focusedSeconds(now);

  /// When the session will end if not paused again.
  DateTime endAt(DateTime now) => now.add(Duration(seconds: remainingSeconds(now)));

  Map<String, dynamic> toJson() => {
        'profileId': profileId,
        'startAt': startAt.toIso8601String(),
        'plannedMinutes': plannedMinutes,
        'type': type.name,
        'subjectId': subjectId,
        'label': label,
        'pausedAt': pausedAt?.toIso8601String(),
        'pausedSeconds': pausedSeconds,
      };
  factory ActiveSession.fromJson(Map<String, dynamic> j) => ActiveSession(
        profileId: j['profileId'] ?? '',
        startAt: DateTime.parse(j['startAt']),
        plannedMinutes: j['plannedMinutes'] ?? 25,
        type: SessionTypeX.parse(j['type']),
        subjectId: j['subjectId'],
        label: j['label'],
        pausedAt: j['pausedAt'] == null ? null : DateTime.tryParse(j['pausedAt']),
        pausedSeconds: j['pausedSeconds'] ?? 0,
      );
}

// ---------------------------------------------------------------- schedules

class BlockSchedule {
  String id;
  String profileId;
  String name;
  List<int> days; // 1 = Monday ... 7 = Sunday (DateTime.weekday)
  int startMin;
  int endMin;
  bool enabled;
  BlockSchedule({
    required this.id,
    required this.profileId,
    required this.name,
    required this.days,
    required this.startMin,
    required this.endMin,
    this.enabled = true,
  });

  /// Same rule as the Android engine (BlockConfig.kt) - keep them in sync.
  bool isActiveAt(DateTime now) {
    if (!enabled) return false;
    final m = now.hour * 60 + now.minute;
    final today = now.weekday;
    final yesterday = today == 1 ? 7 : today - 1;
    if (startMin < endMin) return days.contains(today) && m >= startMin && m < endMin;
    if (startMin > endMin) {
      return (days.contains(today) && m >= startMin) || (days.contains(yesterday) && m < endMin);
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'profileId': profileId,
        'name': name,
        'days': days,
        'startMin': startMin,
        'endMin': endMin,
        'enabled': enabled,
      };
  factory BlockSchedule.fromJson(Map<String, dynamic> j) => BlockSchedule(
        id: j['id'] ?? newId(),
        profileId: j['profileId'] ?? '',
        name: j['name'] ?? 'Schedule',
        days: ((j['days'] as List?) ?? [1, 2, 3, 4, 5]).map((e) => (e as num).toInt()).toList(),
        startMin: j['startMin'] ?? 540,
        endMin: j['endMin'] ?? 660,
        enabled: j['enabled'] ?? true,
      );
}

String fmtMinOfDay(int m) {
  final h = m ~/ 60, mm = m % 60;
  final ap = h >= 12 ? 'PM' : 'AM';
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12:${mm.toString().padLeft(2, '0')} $ap';
}

String fmtMinutes(int m) {
  if (m < 60) return '${m}m';
  final h = m ~/ 60, r = m % 60;
  return r == 0 ? '${h}h' : '${h}h ${r}m';
}

// ---------------------------------------------------------------- rewards

class Reward {
  String id;
  String profileId;
  String title;
  int cost;
  int redeemedCount;
  Reward({
    required this.id,
    required this.profileId,
    required this.title,
    required this.cost,
    this.redeemedCount = 0,
  });
  Map<String, dynamic> toJson() =>
      {'id': id, 'profileId': profileId, 'title': title, 'cost': cost, 'redeemedCount': redeemedCount};
  factory Reward.fromJson(Map<String, dynamic> j) => Reward(
        id: j['id'] ?? newId(),
        profileId: j['profileId'] ?? '',
        title: j['title'] ?? '',
        cost: j['cost'] ?? 10,
        redeemedCount: j['redeemedCount'] ?? 0,
      );
}

class Achievement {
  final String id;
  final String title;
  final String description;
  final bool earned;
  final double progress; // 0..1
  const Achievement(this.id, this.title, this.description, this.earned, this.progress);
}

class InstalledApp {
  final String package;
  final String name;
  final Uint8List? icon; // PNG bytes from Android
  const InstalledApp({required this.package, required this.name, this.icon});
}
