# FocusLock — Focus. Learn. Achieve.

Distraction blocker + study planner + productivity app for **school kids, students / job seekers and working professionals**.
One Flutter codebase for **Android, iOS and Web (PWA)**. Real app blocking on Android (native Kotlin).

## What works in v1

| Area | Status |
|---|---|
| Android app blocking (AccessibilityService, offline, survives restart/reboot) | ✅ |
| Block during focus sessions + automatic schedules (incl. overnight) | ✅ |
| Strict mode (no stop / pause, blocks FocusLock's Settings & uninstall page while blocking) | ✅ |
| Reels / Shorts blocking (Instagram, YouTube, Facebook – best effort) | ✅ |
| Installed app list with real icons, blocked-attempt statistics (measured) | ✅ |
| 4 modes with own dashboards: Primary (1–5), Middle (6–8), High school / college / career, Work | ✅ |
| Goals & roadmaps, subjects, chapters/topics, estimates, target & revision dates | ✅ |
| Smart offline planner (spreads topics until exam date within daily target + revision) | ✅ |
| Daily planner, homework tracker, mock tests with scores, exam countdown, study calendar | ✅ |
| Focus engine: 10–240 min, session types, pause/resume, persisted timestamps, kids auto-breaks | ✅ |
| Stars / points, rewards (parent approves), badges, streaks | ✅ |
| Parent dashboard with PIN (SHA-256 hashed), per-child settings, blocked apps, weekly report | ✅ |
| Analytics: focus time, improvement vs last week, interrupted sessions, best day, per subject | ✅ |
| Multiple profiles per device, light/dark theme, tablet/desktop layout | ✅ |
| Export / delete all data (privacy) | ✅ |
| Focus sounds: binaural 6–40 Hz, Om chant, brown/pink noise, rain (offline loops) | ✅ |
| Website blocking extension, cloud sync, iOS Screen Time | ⏳ next phases – see `DEVELOPMENT_STATUS.md` |

## Get the APK on your phone (no setup on your laptop)

1. Create a new **private** repository on GitHub.
2. Upload this whole folder (keep the `.github` folder!):
   ```bash
   cd focuslock
   git init && git add . && git commit -m "FocusLock v1"
   git branch -M main
   git remote add origin https://github.com/<you>/focuslock.git
   git push -u origin main
   ```
3. On GitHub open **Actions** → *Build FocusLock* → wait ~10 min for the green tick.
4. Open the run → **Artifacts** → download **FocusLock-android-apk** (zip with `app-release.apk`).
5. Send the APK to your phone (Drive / WhatsApp / USB) → open it → allow *Install unknown apps*.
6. Open FocusLock → choose your mode → **Enable now** → in Accessibility turn ON **FocusLock App Blocker**.
7. Xiaomi / Oppo / Vivo / Realme / Samsung: Settings → Apps → FocusLock → Battery → **No restrictions**
   (and *Autostart* ON on Xiaomi), otherwise the phone may kill the blocker.

If the build fails, open the failed step, copy the red error text and send it to Claude.

## Build locally (optional)

Requires Flutter (stable) + Android Studio.

```bash
flutter create --platforms=android,ios,web --org com.focuslock --project-name focuslock .   # once; does not overwrite our files
flutter pub get
flutter analyze
flutter test
flutter run                      # phone connected with USB debugging
flutter build apk --release      # build/app/outputs/flutter-apk/app-release.apk
flutter build web --release      # build/web  (installable PWA)
```

The release APK is signed with the debug key (fine for personal installs). For Play Store, create a keystore and set
`signingConfigs` in `android/app/build.gradle(.kts)`; never commit the keystore.

## Platform capabilities (honest)

| | Android | iPhone / iPad | Web / PWA |
|---|---|---|---|
| Planner, goals, timer, stats, kids & parent | ✅ | ✅ | ✅ |
| Block other apps | ✅ Accessibility Service | ⏳ needs Apple Screen Time (FamilyControls entitlement, Mac + Xcode, Apple Developer account) | ❌ not possible in a browser |
| Block websites | via browser extension (next phase) | Screen Time (later) | Chrome/Edge extension (next phase) |

The app reads this from `lib/core/platform/capabilities.dart` and never pretends to block where it can't.

## Project structure

```
lib/
  app/                 app widget, GoRouter + adaptive navigation
  core/
    platform/          blocker bridge (MethodChannel), platform capabilities
    database/          offline local store (repository boundary)
    theme/             design system (indigo/purple/blue, navy dark mode)
  shared/
    models/            profiles, goals, subjects, topics, tasks, sessions, schedules, rewards
    providers/         AppController (Riverpod ChangeNotifier view-model)
    widgets/           reusable UI: cards, stat tiles, charts, ring, dialogs, PIN gate
  features/            onboarding, dashboard, focus_sessions, app_blocking, goals, study_planner,
                       calendar, scheduling, analytics, achievements, parent_dashboard, profiles, settings
android/app/src/main/  AndroidManifest + Kotlin: MainActivity, BlockerAccessibilityService, BlockConfig
test/                  unit tests (schedules, session math, planner, PIN, persistence) + widget test
.github/workflows/     CI: tests, APK, Web, unsigned iOS build
```

## How blocking works (Android)

1. Flutter sends rules as JSON over `MethodChannel('focuslock/blocker')` → saved in native SharedPreferences.
2. `BlockerAccessibilityService` gets every foreground-window change. If the app is in the active session
   (timestamp `sessionEnd`) or an active schedule, it presses **Home**, records the attempt, and opens the
   FocusLock block screen.
3. Rules use timestamps, so blocking keeps working when the app is closed or the phone restarts, and stops
   by itself when the session ends. No internet is used anywhere.

## Privacy

Everything is stored only on the device (`shared_preferences`). No account, analytics or ads. Parent PIN is stored
as a salted SHA-256 hash. Export and delete-all are in Settings → Privacy & data.
