# Development Progress

## Current phase

Phase 5 — Trusted ranking confirmation and Rule 10 prep (feature freeze window).

## Firebase Emulator local loop — 11 November 2026

- Enabled `EmulatorConfig.useEmulator = true` (Android emulator host `10.0.2.2`)
  for Auth, Firestore, Functions and Storage.
- Added `emulators` block to `firebase.json`.
- Emulator suite started for project `mukladder-4351c`.
- Seeded Auth/Firestore users via `scripts/create-test-users.js`.

## Trusted match confirmation — 11 November 2026

- Hardened Cloud Function `confirmMatchResult` to:
  - require an accepted challenge and opponent confirmation
  - recalculate Normal / G.O.D. rankings via `ranking_engine`
  - rewrite ranking documents with `effectiveAt`, `sourceResultId` and version bump
  - stamp winner `cooldownStartedAt` and both players' `lastChallengeAt`
  - write participant notifications and an audit event with before/after positions
- Wired Android `FirestoreResultRepository.transitionResult` so **confirm** calls
  `confirmMatchResult` instead of a client Firestore write.
- Locked Firestore rules: clients may dispute submitted scores, but may not
  confirm results or complete challenges (Cloud Functions only).
- Rankings collection remains client write-denied.
- Added provisional Rule 10 planner (`inactivity_plan.js`) with unit tests and a
  daily Kampala scheduled job `applyInactivityDrops`.
- Ladder UI prefers server `cooldownStartedAt` when present.

## GitHub issue audit and milestone clearance — 12 November 2026

- Audited all 30 open issues on the GitHub repository against implemented features,
  architecture ADRs, and tests.
- Closed 21 completed issues via GitHub API with implementation reference notes:
  - Technical deliverables & features: #16, #17, #18, #20, #22, #23, #24, #26, #27, #28, #29, #30, #33.
  - Completed phases & milestones: #2, #3, #4, #7, #8, #10, #11, #13.
- Preserved 9 active/pending issues tracking remaining work: #5, #6, #12, #14, #15, #19, #21, #25, #31.

## Verification

- `node --test ranking_engine.test.js inactivity_plan.test.js`: 12 passed
- `dart analyze` on changed libraries: no issues
- `flutter test test/domain_test.dart`: all passed

## Class presentation preparation — 12 November 2026

- Added a launch-time `FIREBASE_EMULATOR_HOST` override so the Android demo
  can connect from either an emulator or a physical phone without source edits.
- Added the non-static Firebase Emulator presentation runbook in
  `docs/DEMO_RUNBOOK.md`.
- The local Firebase CLI is currently blocked on this Mac because Node cannot
  load the installed `simdjson` library; emulator startup and device smoke
  testing still need to be completed after repairing that local toolchain.

## iOS sign-in fix — 13 November 2026

- Firebase initialization and emulator wiring now run on both Android and iOS.
- iOS physical-device demos can use `FIREBASE_EMULATOR_HOST` to reach the Mac
  on the local network instead of falling through to an unreachable backend.

## UI refinement step 1 — 1 December 2026

- Added design tokens and light/dark themes (`lib/app/theme/`, ADR-011).
- Replaced raw status enum names with viewer-aware status chips on challenge
  cards, results and Treasurer payment status.
- Replaced numeric dates with friendly labels and relative "active" times.
- Raised hero-card label contrast; removed hard-coded white card colours so
  dark mode works.
- Verification: `flutter analyze` clean; `flutter test` 46 passed (new
  `test/presentation_labels_test.dart`).

## Stabilisation step 1 — 1 December 2026

- Emulator use is now a launch flag (`USE_FIREBASE_EMULATOR`, default `true`
  in debug builds) instead of a source edit; release builds never use it.
- Replaced the broken Dart-only CI workflow with `.github/workflows/ci.yml`:
  Flutter format/analyze/test and Cloud Functions `npm test` jobs.
- Project direction: keep Firebase for now; prefer free and open-source
  tools for everything else (recorded in ADR-012).

## Server-side challenge eligibility — 1 December 2026

- Added `functions/challenge_eligibility.js` (pure, 9 Node tests) mirroring
  `ChallengeRules`: four-positions-above limit for Normal challenges,
  6 a.m.–8 p.m. Kampala placement window, 1–3 day scheduling and the
  two-day winner cooldown.
- Added the `createChallenge` callable: checks approved membership, reads
  rankings and the challenger's cooldown in a transaction, uses server time,
  and writes the challenge.
- `FirestoreChallengeRepository` now places challenges through the callable;
  local checks remain for instant feedback.
- `firestore.rules`: client challenge creation is now denied.
- Verification: `flutter analyze` clean, `flutter test` 46 passed,
  `npm test` 31 passed. Not yet run against the emulator or deployed.

## Server rules, push and UI refinement — 1 December 2026

- `submitMatchResult` callable enforces the 8 p.m. match-day deadline with
  server time and notifies the opponent; client result creation is denied.
- Push notifications: devices register FCM tokens under
  `users/{uid}/pushTokens`; `deliverPushNotification` sends every new in-app
  notification and prunes dead tokens. Tokens are removed before sign-out.
- Split the 2,800-line `lib/app/app.dart` into per-feature presentation files.
- Ladder: single-card standings, medal badges, inline "Challenge" button for
  eligible opponents, weekly movement arrows (server stores
  `previousPosition`), contextual hero line, pull-to-refresh and skeleton.
- Challenges: "Needs your action / Upcoming / History" sections, opponent
  names, visible deadlines, one primary action, set-by-set score entry.
- Sign-in: inline field validation, show/hide password, autofill.
- Shared `EmptyState` for empty and error screens; 200% text-scale test.
- Verification: `flutter analyze` clean, `flutter test` 53 passed,
  `npm test` 37 passed. Not yet run on a device, emulator or deployed project.

## Emulator smoke test — 1 December 2026

- Firebase Emulator Suite runs on this Mac (Firebase CLI 15.34.1, Node 22,
  Java 26). The CLI's own emulator download kept being cut off; the files
  were fetched with a resumable download and matched the published SHA-256
  checksums.
- Added `scripts/smoke-test-emulator.js`: 20 checks covering challenge
  placement rules, the 8 p.m. result deadline, confirmation and ranking
  change (#4 → #1 with `previousPosition`), winner cooldown, duplicate
  confirmation, opponent notification, push trigger, and Firestore rules
  denying direct challenge, result and push-token writes. Result: 20 passed.
- Fixed the runbook: Firebase CLI 15 has no `--host` flag.

## Security-rules tests — 1 December 2026

- Added `tests/rules/` (ADR-013): 35 tests with `@firebase/rules-unit-testing`
  for Firestore (users, players, challenges, results, rankings, points, audit,
  notifications, push tokens) and Storage (profile photos). Run with
  `cd tests/rules && npm test`; the emulators start and stop automatically.
  Result: 35 passed. A deliberately loosened rankings rule was caught.
- CI gained a `security-rules` job running the same tests.

## First CI run on GitHub — 1 December 2026

- Pushed to `main`; the Functions and security-rules jobs passed.
- The Flutter job failed at `flutter analyze`: CI picked up the latest stable
  (3.50.1) while development uses 3.47.7, where analyze is clean (also
  verified on a fresh clone). CI is now pinned to 3.47.7.

## Calendar export and shared standings — 1 December 2026

- Accepted challenges with a match date show **Add to calendar**, which opens
  the phone's calendar with an all-day event (ADR-014).
- The Ladder app bar has **Share standings**: the top 10 with recent
  movement, as plain text through the share sheet.
- Pure Dart builders `MatchCalendarEntry` and `standingsShareText` with unit
  tests, plus widget tests through a fake `DeviceActions`.

## Player record and ranking history — 1 December 2026

- Profile shows **Your record** (played, won, lost, streak, win rate) and
  head-to-head against each opponent, from confirmed results only.
- Cloud Functions append `players/{id}/rankingHistory` entries on join,
  new-player placement, confirmed match and inactivity drops; the profile
  draws them as a **Ranking history** chart (fl_chart, ADR-015).
- Match history uses friendly dates and shows Won / Lost.
- Tests: PlayerStats, timeline and widget tests; 2 new rules tests (37
  pass); smoke test gained a history check (21/21 pass).

## Match reminders and Admin announcements — 1 December 2026

- One scheduled Function reminds both players at 18:00 the day before,
  07:00 on match day and 17:00 if no score has been submitted (ADR-016; times
  provisional). Duplicate-safe ids.
- Admin workspace has **Announcements → New**: the `sendAnnouncement`
  callable notifies every approved, active member (push via the existing
  trigger) and writes an audit event.
- Tests: 8 new Functions unit tests, 1 rules test (38 pass), 2 widget
  tests, 3 new smoke checks (24/24 pass). The scheduled jobs are covered by
  unit tests only; the emulator does not run schedules.

## Spreadsheet exports and Admin dashboard tiles — 1 December 2026

- Admin app bar **Export to spreadsheet**: standings, members and payments,
  matches and results (CSV via the share sheet). Treasurer can export the
  standings with payment status (ADR-017).
- Admin dashboard counts are now a grid of tiles with two new counts:
  **Payments to verify** and **Matches this week**; tiles needing action are
  highlighted. One column at large text sizes.
- Tests: CSV encoding (quoting, formula guard, BOM), the three builders and
  the export menu; 80 Flutter tests pass.

## Inter typeface and offline banner — 1 December 2026

- Inter 4.1 (OFL) bundled and used by the light and dark themes; licence
  listed on the licences page (ADR-018).
- "You're offline" banner above the navigation bar via connectivity_plus;
  saved data stays browsable and writes sync on reconnect.
- Tests: theme/font asset test, offline banner widget test, isOffline unit
  test.

## Join QR code and Kiswahili / Luganda menus — 1 December 2026

- Admin workspace **Invite players → Show**: QR code for
  `mukladder://app/join`, plus "Share link"; the `/join` route opens the
  create-account form (ADR-019).
- Profile **Language**: phone language, English, Kiswahili or Luganda
  (saved on the phone). Navigation, offline banner and sign-out are
  translated; Material widgets fall back to English for Luganda.
- Tests: ARB completeness, date picker in all three languages, language
  switch from the profile, QR dialog, join route; 93 Flutter tests pass.
  The tests caught and fixed a QR dialog layout crash and a language sheet
  overflow.

## Password reset, account deletion and release signing — 1 December 2026

- Sign-in form has **Forgot password?** (Firebase reset email; same message
  whether or not the account exists).
- Profile has **Delete account** (type DELETE to confirm) backed by the
  `deleteMyAccount` callable (ADR-020). Ranked players become "Former
  player" with an unchanged position and the Admin is notified.
- Release builds sign with `android/key.properties` when present;
  `docs/RELEASE.md` covers the upload key, app ID change and Play listing.
- Tests: 5 Functions unit tests, 3 password-reset widget tests, 1 deletion
  widget test, 7 new smoke checks (31/31 pass); 97 Flutter tests pass.

## App Check and email verification — 1 December 2026

- App Check activated in the app (Play Integrity in release, debug
  provider in debug). Callable enforcement follows `ENFORCE_APP_CHECK`
  (off by default); verified on the emulator that token-less calls get
  HTTP 401 when it is on (ADR-021).
- New accounts get a verification email; the join request needs a verified
  email (server-checked). Membership card offers *Resend email* and *I've
  verified*. Seed accounts are created verified.
- Tests: App Check option unit test, unverified-player widget test,
  2 emulator checks for the join gate; 98 Flutter, 52 Functions and 38
  rules tests pass.

## Player directory, ladder search and onboarding — 1 December 2026

- Tap a player on the ladder to open their profile: position, weekly
  movement, activity, ranking chart and your head-to-head record.
- **Search players** box above the standings (positions unchanged).
- Four-page intro on first launch (Skip / Next / Get started), reopened
  from Profile → *How the ladder works* (ADR-022).
- Tests: search filter, intro rule phrases, intro flow and skip, profile
  navigation, ladder search; 105 Flutter tests pass.

## Admin dispute workflow — 1 December 2026

- Admins are notified when a score is disputed and decide it in the Admin
  workspace: uphold, correct (challenger first) or void, with a written
  reason shared with both players and audited (ADR-023).
- Uphold and correct reuse the trusted confirmation code
  (`applyMatchOutcome`); void changes no positions. Rules no longer allow
  direct Admin edits of results.
- Tests: 3 Functions unit tests, 1 rules test (39 pass), 4 Flutter tests
  (109 pass), and `scripts/smoke-test-disputes.js` (17/17 on the
  emulators, independent of the time of day).

## Documentation overhaul — 2 December 2026

- README rewritten: purpose, features by role, architecture diagrams,
  repository layout, quick start with emulators and demo accounts, testing,
  CI, deployment, configuration, security summary, status and a
  documentation map.
- New: `docs/USER_GUIDE.md` (every screen for players, Admin, Treasurer),
  `docs/CLOUD_FUNCTIONS.md` (function reference), `docs/SECURITY.md`,
  `docs/README.md` (index), `CONTRIBUTING.md`, and folder guides in
  `functions/`, `tests/rules/`, `lib/`.
- Rewritten or refreshed: `ARCHITECTURE.md`, `DATA_MODEL.md` (every
  collection, field and state diagram), `TESTING.md` (test inventory),
  `SETUP.md` (prerequisites and emulators), `PROJECT_CONTEXT.md` (current
  state), `scripts/README.md`.

## Beginner "Start Here" guide — 2 December 2026

- `docs/START_HERE.md`: what the ladder is, installing the APK (including
  "unknown apps" permission), sign-up, email verification, joining, paying,
  first challenge, score entry, confirmation, a troubleshooting table and a
  glossary. Linked from the README, docs index and user guide.
- Screenshots still to add once the app runs on a phone.

## One-step PC simulation — 25 December 2026
- `scripts/simulate.js` (Node, no new dependencies): starts or reuses the
  Firebase emulators, seeds demo or season data, boots or reuses an Android
  virtual device, runs `flutter run`, and stops the Firebase emulators it
  started on exit. Works on Windows, macOS and Linux.
- Fixed: debug builds could not sign in against the emulators ("Cleartext
  HTTP traffic to 10.0.2.2 not permitted"). Android blocks plain HTTP by
  default and the emulators only speak HTTP. Added a debug-only
  `network_security_config.xml` (`android/app/src/debug/`); release and
  profile builds keep HTTPS only. The Node smoke tests never caught this
  because they do not go through the Android app.
- Verified on the Pixel_10a AVD (API 37.1, x86_64): cold start from nothing,
  the reuse path with a running AVD, onboarding, and Admin sign-in showing
  the seeded pending registration. `dart format`, `flutter analyze` (clean),
  `flutter test` (109 passed), Functions `npm test` (55 passed).
- On this Intel Mac the AVD is very slow while the Firebase emulators and
  the Gradle build run (repeated "System UI isn't responding").

## Visual redesign — 25 December 2026
- New design system and shared UI kit (ADR-024): tokens, a full Inter type
  scale, themed components and `lib/app/presentation/ui_kit.dart`.
- Redesigned sign-in, onboarding, ladder, challenges, alerts, profile,
  player profile, membership card, Admin and Treasurer screens.
- Tabs are now Ladder, Challenges, Alerts, Profile, with a badge for
  challenges waiting for you and for unread alerts.
- Admin and Treasurer app bars gained an account button (they had no way
  back to Profile except the system back gesture).
- Checked on the Pixel_10a emulator with the 2026 season seed: sign-in,
  ladder, player profile, profile, challenges, alerts and the Admin
  dashboard. Fixed on the way: truncated opponent names on challenge
  cards, misaligned hero numbers, "You are #2" shown on another player's
  chart.
- Tests: some widget tests now scroll a target into view before tapping
  it (the new layouts are taller); the Admin test follows the new section
  order. `flutter analyze` clean; 109 Flutter tests pass.

## New launcher icon — 26 December 2026
- New icon: a tennis ball above a winner's podium on the brand green
  gradient with faint court lines, matching the in-app hero cards.
- Android 8+ now gets a proper adaptive icon (vector background,
  foreground and monochrome layers), so it fits every launcher mask and
  supports Android 13 themed icons; older Android uses regenerated PNGs.
- `scripts/generate_icons.py` renders the legacy icons, the in-app logo and
  a 512 px Google Play icon from `assets/brand/source/*.svg`.
- Launcher label is now "MUKLadder" instead of "mukladder".
- Checked on the Pixel_10a emulator (home screen and splash screen);
  `flutter build apk --debug` succeeds.

## Known limitations and blockers

- Official MUK Ladder Rules, 2025 source PDF is still not in the repository;
  Rule 10 inactivity remains provisional pending Admin confirmation.
- Functions / rules still need deploying to `mukladder-4351c`, then a smoke
  test on real phones (the emulator smoke test passes).
- Matches with no result after the 8 p.m. deadline, and walkovers
  (Rules 7–9), are not automated; the exact consequences need confirming.
- Cloud Functions are covered by the emulator smoke script, not by CI.
- Real-user usability sessions are not documented as completed.
- Kiswahili and Luganda strings are unreviewed drafts and cover only the
  main menus.
- The join QR code opens the app only where it is already installed.
- The app ID is still `com.example.mukladder`; Google Play needs a new one
  registered in Firebase (owner action, `docs/RELEASE.md`).
- No privacy policy yet; required for the Play listing.
- App Check enforcement is off until the app is registered for App Check.
- `scripts/smoke-test-emulator.js` places real challenges, so it only
  passes between 6 a.m. and 8 p.m. Kampala time (the placement window).

## Next

See [NEXT_STEPS.md](NEXT_STEPS.md).
