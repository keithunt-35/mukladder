# Next Steps

## Current state — 1 December 2026

Rule-sensitive writes (challenge placement, result submission, result
confirmation, rankings) now run in Cloud Functions, push notifications are
wired, and the main screens have been refined. What remains needs the
project owner, the Ladder Admin, or a working emulator / Firebase project.

## 1. Try the app on the emulator

- Emulator smoke test passes (`node scripts/smoke-test-emulator.js`, 20
  checks). Still to do: click through the same flow in the Android app
  against the emulator, including the new ladder and challenge screens.

## 2. Optional: run the Functions smoke test in CI

- Rules tests run in CI. `scripts/smoke-test-emulator.js` could also run in
  CI with `firebase emulators:exec` after seeding.

## 3. Deploy (owner action)

- `firebase deploy --only functions,firestore:rules,storage` to
  `mukladder-4351c`. Deploy rules and functions together: the new rules
  deny direct challenge and result creation.
- Repeat the smoke test on real phones, including push delivery.

## 4. Confirm rule ambiguities with the Ladder Admin / lecturer

- Obtain the MUK Ladder Rules, 2025 source document.
- What happens when no result is submitted by 8 p.m., and walkovers /
  unfinished matches (Rules 7–9); then automate them with a scheduled job.
- G.O.D. consequences, alternative-date window, Rule 10 inactivity.
- Admin vs Treasurer duties for disputes and walkovers; whether sign-in should
  keep the explicit role selector (ADR-009).

- Confirm the reminder times (18:00 day before, 07:00 match day, 17:00 if
  no score yet) — ADR-016.

## 5. Submission and release

- Tag a release candidate after the smoke test; rehearse the demo; finish the
  report, architecture diagram and peer-evaluation forms; run usability
  sessions with real players.

## 6. Upgrade Flutter (3.47.7 -> 3.50.x)

- CI is pinned to 3.47.7. Upgrading locally and in `ci.yml` together will
  surface new analyzer findings (the unpinned CI run failed analyze on
  3.50.1) and the Kotlin Gradle Plugin warning from the Firebase plugins;
  upgrade the Firebase plugins at the same time.

## 7. Optional UI follow-ups

- Bundled open-source typeface (for example Inter, SIL OFL) — needs an ADR
  and the font files added as assets.
- Friendly dates in profile match history; Admin dashboard stat tiles.

## Registration / membership notes (unchanged)

- New accounts start without a join request. Admin verifies the UGX 40,000 fee
  after an external payment reference, then assigns an initial position.
- The app does not collect or automatically validate money.
- Firebase CLI deploy and production credential steps remain owner actions.
