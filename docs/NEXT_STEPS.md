# Next Steps

## Current state — 1 December 2026

Rule-sensitive writes (challenge placement, result submission, result
confirmation, rankings) now run in Cloud Functions, push notifications are
wired, and the main screens have been refined. Player features added on
1 December: calendar export, shared standings, player record and ranking
chart, match reminders, Admin announcements, CSV exports, dashboard tiles,
Inter font, offline banner, join QR code and Kiswahili / Luganda menus
(ADR-014 to ADR-019). What remains needs the project owner, the Ladder
Admin, native speakers, or a real phone.

## 1. Try the app on a phone

- `node scripts/simulate.js` runs the app on an Android virtual device
  against the emulators, and sign-in works there (cleartext fix, 25
  December). Still to do: click through the player flows in the simulator
  (challenge, score, confirm), then repeat on a physical Android phone,
  including calendar, share sheet, CSV export, the QR code (scan it with a
  second phone) and the language switch.
- Physical phones on the LAN rely on the same debug-only cleartext config;
  confirm sign-in works with `FIREBASE_EMULATOR_HOST`.

## 1a. Design follow-ups (ADR-024)
- Check dark mode and 200% text on a real phone (covered by a widget
  test, not yet by eye).
- Take screenshots of the redesigned screens for `docs/START_HERE.md` and
  the report.
- The Firestore ranking stream throws when a ranking document has no
  `displayName` and no matching player (seen once with the season seed);
  make `_fromDocument` tolerate it.

## 1a-2. Icon follow-ups
- Use `assets/brand/play_store_icon.png` for the Play listing.
- The iOS and web icons (`ios/Runner/Assets.xcassets`, `web/icons`) still
  use the Flutter defaults; regenerate them from the same SVGs when those
  platforms are set up.

## 1b. Firebase CLI 16
- CI pins `firebase-tools@15` because CLI 16 (16 December 2026) needs
  Java 25 for the emulators and CI uses Java 21; the rules job failed from
  then until the pin. To upgrade, set `java-version: 25` and drop the pin
  in `.github/workflows/ci.yml`, and raise the Java minimum in
  `docs/SETUP.md` and the README.

## 2. Optional: run the Functions smoke test in CI

- Rules tests run in CI. `scripts/smoke-test-emulator.js` could also run in
  CI with `firebase emulators:exec` after seeding.

## 3. Deploy (owner action)

- `firebase deploy --only functions,firestore:rules,storage` to
  `mukladder-4351c`. Deploy rules and functions together: the new rules
  deny direct challenge and result creation. Scheduled functions use Cloud
  Scheduler (Blaze plan; three free jobs per billing account). The project
  uses two: inactivity drops and one reminder job.
- Repeat the smoke test on real phones, including push delivery.

## 3a. Switch on App Check (owner action, after the app ID change)

- Firebase Console → App Check: register the Android app with Play
  Integrity (and add the debug token printed by debug builds).
- Set `ENFORCE_APP_CHECK=true` in `functions/.env` and redeploy functions;
  enforce App Check for Firestore and Storage in the console.

## 4. Confirm rule ambiguities with the Ladder Admin / lecturer

- How disputes should be settled: when to uphold, correct or void, and
  whether a voided match must be replayed (ADR-023).
- What happens to a ranked player's position when they delete their
  account or leave (currently: unchanged, shown as "Former player", Admin
  notified — ADR-020).

- Obtain the MUK Ladder Rules, 2025 source document.
- What happens when no result is submitted by 8 p.m., and walkovers /
  unfinished matches (Rules 7–9); then automate them with a scheduled job.
- G.O.D. consequences, alternative-date window, Rule 10 inactivity.
- Admin vs Treasurer duties for disputes and walkovers; whether sign-in should
  keep the explicit role selector (ADR-009).

- Confirm the reminder times (18:00 day before, 07:00 match day, 17:00 if
  no score yet) — ADR-016.

## 5. Submission and release

- Google Play: choose the permanent app ID and register it in Firebase,
  create the upload key, write a privacy policy and fill in the Data
  safety form — see `docs/RELEASE.md`.

- Tag a release candidate after the smoke test; rehearse the demo; finish the
  report, architecture diagram and peer-evaluation forms; run usability
  sessions with real players.

## 6. Upgrade Flutter (3.47.7 -> 3.50.x)

- CI is pinned to 3.47.7. Upgrading locally and in `ci.yml` together will
  surface new analyzer findings (the unpinned CI run failed analyze on
  3.50.1) and the Kotlin Gradle Plugin warning from the Firebase plugins;
  upgrade the Firebase plugins at the same time.

## 6a. Beginner documentation

- Add screenshots to `docs/START_HERE.md` once the app runs on a phone.
- Add the APK download location or Play Store link to Step 1 once one
  exists.

## 7. Translations, invites and intro

- When the official rules are confirmed, re-check the onboarding wording in
  `lib/features/onboarding/domain/onboarding_pages.dart`.

- Have native speakers review `lib/l10n/app_sw.arb` and `app_lg.arb`, then
  move more screen text into the ARB files.
- Once the app has a download page or store listing, point the join QR code
  at an https link that opens the app or the download page.


## Registration / membership notes (unchanged)

- New accounts start without a join request. Admin verifies the UGX 40,000 fee
  after an external payment reference, then assigns an initial position.
- The app does not collect or automatically validate money.
- Firebase CLI deploy and production credential steps remain owner actions.
