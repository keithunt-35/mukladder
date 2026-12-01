# Next Steps

## Current state — 1 December 2026

Rule-sensitive writes (challenge placement, result submission, result
confirmation, rankings) now run in Cloud Functions, push notifications are
wired, and the main screens have been refined. What remains needs the
project owner, the Ladder Admin, or a working emulator / Firebase project.

## 1. Run locally on the Firebase Emulator (needs owner go-ahead)

- First `firebase emulators:start` downloads the emulator programs from
  Google. Then seed with `node scripts/create-test-users.js`.
- Smoke test on two accounts: challenge → accept → submit score on match
  day → opponent confirms → ladder positions, movement arrows, cooldown,
  notifications. Check a disputed score does **not** change rankings and a
  late result is rejected.

## 2. Add emulator-backed tests

- Firestore rules tests (deny direct challenge/result/ranking writes, push
  token ownership) and callable tests for `createChallenge`,
  `submitMatchResult` and `confirmMatchResult`. Candidate library:
  `@firebase/rules-unit-testing` (Apache-2.0); record an ADR first.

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

## 5. Submission and release

- Tag a release candidate after the smoke test; rehearse the demo; finish the
  report, architecture diagram and peer-evaluation forms; run usability
  sessions with real players.

## 6. Optional UI follow-ups

- Bundled open-source typeface (for example Inter, SIL OFL) — needs an ADR
  and the font files added as assets.
- Friendly dates in profile match history; Admin dashboard stat tiles.

## Registration / membership notes (unchanged)

- New accounts start without a join request. Admin verifies the UGX 40,000 fee
  after an external payment reference, then assigns an initial position.
- The app does not collect or automatically validate money.
- Firebase CLI deploy and production credential steps remain owner actions.
