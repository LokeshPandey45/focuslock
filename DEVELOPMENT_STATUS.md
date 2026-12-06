# FocusLock – DEVELOPMENT STATUS

_Last updated: 2026-12-06 · Version 1.0 (v1 = offline Android-first release)_

**2026-12-06:** First APK built on Codemagic, installed on the owner's Android phone. Blocking + strict mode confirmed working. Play Protect blocks sideloaded Accessibility apps in India – install with Play Protect scanning paused or via `adb install`.

If a new chat starts, continue from this file.

## Build status

| Item | Status |
|---|---|
| Source written | ✅ |
| Compiled / run | ✅ Compiles on Codemagic (GitHub Actions blocked by an account billing lock). APK installed and working on a real phone. |
| Tests | 11/11 logic tests pass; widget test fixed (no pumpAndSettle) |
| Static checks done | Bracket balance on all Dart/Kotlin files, import paths resolve |

## Phases

| Phase | Scope | Status |
|---|---|---|
| 1 | Flutter setup, design system, feature-first structure, Riverpod, GoRouter, adaptive nav | ✅ |
| 2 | Onboarding, mode selection, profiles, 4 dashboards (Primary, Middle, Career/High school, Work) | ✅ (no login – local profiles) |
| 3 | Supabase auth, PostgreSQL + RLS, sync, conflict handling | ⏳ v2 |
| 4 | Goals/roadmaps, subjects, chapters/topics, planner, smart plan, homework, mock tests, exam countdown, calendar | ✅ |
| 5 | Focus engine (presets/custom, types, pause/resume, strict, kids auto breaks, persisted timestamps), stats | ✅ |
| 6 | Android native blocking (AccessibilityService, schedules, strict anti-bypass, Reels/Shorts, app list + icons, attempt stats) | ✅ |
| 7 | iOS Screen Time (FamilyControls / ManagedSettings / DeviceActivity) | ⏳ needs Mac, Xcode, Apple Developer account + Family Controls entitlement |
| 8 | Chrome / Edge website-blocking extension (MV3, declarativeNetRequest) | ⏳ v2 |
| 9 | PWA polish (manifest done), mobile browser experience | 🟡 partial |
| 10 | Parent dashboard + PIN, rewards, badges, analytics | ✅ (accountability sharing = copy report; online sharing in v2) |
| 11 | Integration / device testing | ⏳ after first APK |
| 12 | CI build (APK, Web, unsigned iOS), README, docs | ✅ |

## Files created

- `android/app/src/main/AndroidManifest.xml`, `res/xml/accessibility_service_config.xml`, `res/values/strings.xml`
- `android/app/src/main/kotlin/com/focuslock/focuslock/{MainActivity,BlockerAccessibilityService,BlockConfig}.kt`
- `lib/main.dart`, `lib/app/{app,router}.dart`
- `lib/core/{platform/blocker.dart, platform/capabilities.dart, database/local_store.dart, theme/app_theme.dart}`
- `lib/shared/{models/models.dart, providers/app_controller.dart, widgets/widgets.dart}`
- `lib/features/...` – onboarding, dashboard, focus_sessions (setup sheet, active, complete), app_blocking (banner,
  picker, blocked screen), goals (list, detail, subject detail), study_planner (planner, homework, task tile),
  calendar, scheduling, analytics, achievements, parent_dashboard, profiles, settings
- `test/core_logic_test.dart`, `test/widget_test.dart`
- `.github/workflows/build.yml`, `web/manifest.json`, `README.md`, this file

## Known limitations / decisions

- **Local storage** uses `shared_preferences` JSON behind `LocalStore` (works on Android, iOS and Web with no codegen).
  Drift/SQLite was in the brief; it needs `build_runner` code generation which could not be run here. Swap is isolated
  to `LocalStore` + `AppController` load/save. Planned with Phase 3.
- **State**: Riverpod `ChangeNotifierProvider` around one `AppController` view-model (simple, no codegen). Can be split
  into per-feature Notifiers later.
- **Usage time inside distracting apps** (UsageStatsManager) not yet – only blocked attempts are measured. UI says so.
- **Block screen** is the Flutter screen opened by the service after pressing Home. If a phone refuses to open it
  from the background, the user is still sent Home (blocking still works).
- **Reels detection** depends on Instagram/YouTube view IDs – best effort, may need updates when those apps change.
- **Notifications** (session complete, reminders) not added yet – planned with `flutter_local_notifications`.
- **Schedules** enforce the *active profile's* rules on the device.
- **Kids pause** keeps apps blocked for up to 2 h; adults' pause unblocks.

## Next implementation steps

1. ✅ Done: CI build + install on phone. Next: app icon & splash, feedback from daily use.
2. Notifications + UsageStatsManager screen-time stats.
3. Phase 8: Chrome/Edge extension.
4. Phase 3: Supabase schema + RLS + auth + sync (offline-first queue, `updated_at` server timestamps, last-write-wins per record).
5. Phase 7: iOS Screen Time module (Swift) once an Apple Developer account and Mac are available.
