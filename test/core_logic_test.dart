import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:focuslock/shared/models/models.dart';
import 'package:focuslock/shared/providers/app_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('BlockSchedule', () {
    test('daytime schedule is active only inside the window on selected days', () {
      final s = BlockSchedule(id: '1', profileId: 'p', name: 'Study', days: [1, 2, 3, 4, 5], startMin: 9 * 60, endMin: 11 * 60);
      expect(s.isActiveAt(DateTime(2026, 12, 7, 10, 0)), isTrue); // Monday
      expect(s.isActiveAt(DateTime(2026, 12, 7, 11, 0)), isFalse);
      expect(s.isActiveAt(DateTime(2026, 12, 6, 10, 0)), isFalse); // Sunday
    });

    test('overnight schedule continues after midnight', () {
      final s = BlockSchedule(id: '1', profileId: 'p', name: 'Bed', days: [7], startMin: 23 * 60, endMin: 6 * 60);
      expect(s.isActiveAt(DateTime(2026, 12, 6, 23, 30)), isTrue); // Sunday night
      expect(s.isActiveAt(DateTime(2026, 12, 7, 5, 0)), isTrue); // Monday early morning
      expect(s.isActiveAt(DateTime(2026, 12, 7, 23, 30)), isFalse); // Monday night not selected
    });

    test('disabled schedule is never active', () {
      final s = BlockSchedule(id: '1', profileId: 'p', name: 'x', days: [1, 2, 3, 4, 5, 6, 7], startMin: 0, endMin: 1439, enabled: false);
      expect(s.isActiveAt(DateTime(2026, 12, 7, 10)), isFalse);
    });
  });

  group('ActiveSession', () {
    test('remaining time excludes paused time', () {
      final start = DateTime(2026, 12, 6, 10, 0, 0);
      final a = ActiveSession(profileId: 'p', startAt: start, plannedMinutes: 25, type: SessionType.study, pausedSeconds: 300);
      final now = start.add(const Duration(minutes: 15));
      expect(a.focusedSeconds(now), 10 * 60);
      expect(a.remainingSeconds(now), 15 * 60);
    });

    test('focused time never exceeds planned time', () {
      final start = DateTime(2026, 12, 6, 10);
      final a = ActiveSession(profileId: 'p', startAt: start, plannedMinutes: 25, type: SessionType.study);
      expect(a.remainingSeconds(start.add(const Duration(hours: 2))), 0);
    });

    test('json round trip', () {
      final a = ActiveSession(profileId: 'p', startAt: DateTime(2026, 1, 1), plannedMinutes: 45, type: SessionType.coding, label: 'LeetCode');
      final b = ActiveSession.fromJson(a.toJson());
      expect(b.plannedMinutes, 45);
      expect(b.type, SessionType.coding);
      expect(b.label, 'LeetCode');
    });
  });

  group('AppController', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    test('career starter plan creates the .NET roadmap', () async {
      final c = AppController();
      await c.init();
      await c.createProfile(name: 'Lokesh', mode: UserMode.career);
      expect(c.myGoals.length, 1);
      expect(c.mySubjects.map((s) => s.name), containsAll(['C#', 'ASP.NET Core', 'Azure', 'Microservices']));
    });

    test('smart planner respects the daily target and does not duplicate topics', () async {
      final c = AppController();
      await c.init();
      await c.createProfile(name: 'A', mode: UserMode.career);
      await c.updateProfile((p) => p.dailyTargetMinutes = 90);
      final added = await c.generatePlan(goalId: c.myGoals.first.id);
      expect(added, greaterThan(0));
      final perDay = <String, int>{};
      for (final t in c.myTasks) {
        perDay[t.date] = (perDay[t.date] ?? 0) + t.minutes;
      }
      expect(perDay.values.every((m) => m <= 90), isTrue);
      final again = await c.generatePlan(goalId: c.myGoals.first.id);
      expect(again, 0);
    });

    test('kids homework gives stars and parent PIN is verified', () async {
      final c = AppController();
      await c.init();
      await c.createProfile(name: 'Rudransh', mode: UserMode.primary);
      await c.setPin('1234');
      c.lockParent();
      expect(c.verifyPin('0000'), isFalse);
      expect(c.verifyPin('1234'), isTrue);
      final t = await c.addTask(title: 'Maths page 12', date: DateTime.now(), kind: TaskKind.homework);
      await c.toggleTask(t.id);
      expect(c.profile!.points, 3);
      expect(c.profile!.effectiveStrict, isTrue);
    });

    test('focus session records minutes and points', () async {
      final c = AppController();
      await c.init();
      await c.createProfile(name: 'W', mode: UserMode.work, starterPlan: false);
      await c.startSession(minutes: 25, type: SessionType.deepWork);
      expect(c.hasActive, isTrue);
      final s = c.finishSession(completed: true);
      expect(s!.minutes, 25);
      expect(c.todayMinutes, 25);
      expect(c.profile!.points, 25 ~/ 5 + 5);
    });

    test('backup restores everything on a fresh device', () async {
      final c = AppController();
      await c.init();
      await c.createProfile(name: 'Backup', mode: UserMode.career);
      await c.setPin('4321');
      await c.startSession(minutes: 10);
      c.finishSession(completed: true);
      final raw = c.backupJson();
      expect(c.inspectBackup(raw).$1, 1);

      SharedPreferences.setMockInitialValues({});
      final fresh = AppController();
      await fresh.init();
      expect(fresh.onboarded, isFalse);
      await fresh.restoreBackup(raw);
      expect(fresh.profile!.name, 'Backup');
      expect(fresh.mySubjects.length, c.mySubjects.length);
      expect(fresh.totalMinutes, 10);
      fresh.lockParent();
      expect(fresh.verifyPin('4321'), isTrue);
      expect(() => fresh.inspectBackup('{"hello":1}'), throwsFormatException);
    });

    test('data persists across restarts', () async {
      final c = AppController();
      await c.init();
      await c.createProfile(name: 'Persist', mode: UserMode.middle, starterPlan: false);
      await c.addGoal('Science exam', GoalKind.exam, '2027-03-01');
      final c2 = AppController();
      await c2.init();
      expect(c2.profile!.name, 'Persist');
      expect(c2.myGoals.single.title, 'Science exam');
    });
  });
}
