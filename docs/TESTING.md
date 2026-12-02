# Testing Guide

MUKLadder is tested at five levels. All of them run without a real Firebase
project.

| Level | Tool | Location | Runs in CI |
|---|---|---|---|
| Dart unit tests (pure rules and helpers) | `flutter_test` | `test/*_test.dart` | yes |
| Widget tests (screens with fakes) | `flutter_test` | `test/widget_test.dart` and feature tests | yes |
| Cloud Functions unit tests (pure modules) | `node:test` | `functions/*.test.js` | yes |
| Security-rules tests | `@firebase/rules-unit-testing` + emulators | `tests/rules/` | yes |
| End-to-end emulator checks | Node scripts + Emulator Suite | `scripts/smoke-test-*.js` | no (manual) |

## Quick commands

From the repository root:

```bash
flutter pub get
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test
```

```bash
cd functions && npm ci && npm test
```

```bash
cd tests/rules && npm ci && npm test   # starts and stops Firestore + Storage emulators (needs Java)
```

End-to-end (Auth, Firestore and Functions emulators, seeded):

```bash
firebase emulators:exec --project mukladder-4351c --only auth,firestore,functions \
  "node scripts/create-test-users.js && node scripts/smoke-test-emulator.js"

firebase emulators:exec --project mukladder-4351c --only auth,firestore,functions \
  "node scripts/create-test-users.js && node scripts/smoke-test-disputes.js"
```

Or keep the emulators running (`firebase emulators:start --project
mukladder-4351c`) and run the seed and scripts in another terminal.

> **Time-of-day caveat:** `smoke-test-emulator.js` places real challenges,
> which the rules only allow **between 6 a.m. and 8 p.m. Kampala time**.
> Outside that window it stops at the first placement. The disputes script
> seeds its own matches and works at any time.

## What is covered

### Flutter (`test/`, about 110 tests)

| File | Covers |
|---|---|
| `domain_test.dart` | challenge rules, transitions, scores, provisional calculator, walkovers |
| `ranking_entry_test.dart` | weekly movement |
| `challenge_sections_test.dart` | *Needs your action / Upcoming / History* grouping |
| `presentation_labels_test.dart` | status labels and friendly dates |
| `player_insights_test.dart` | record, streaks, head-to-head, ranking timeline, chart description |
| `sharing_and_calendar_test.dart` | calendar events, shared standings text |
| `csv_export_test.dart` | CSV quoting, formula guard, BOM, export builders |
| `export_menu_test.dart` | sharing a CSV file |
| `announcement_card_test.dart` | sending announcements and errors |
| `invite_test.dart` | join link, QR dialog, `/join` screen |
| `localization_test.dart` | ARB completeness, all three languages load, Luganda fallback |
| `connectivity_test.dart` | offline detection |
| `theme_font_test.dart` | Inter bundled and used |
| `password_reset_test.dart` | reset link flow |
| `onboarding_and_search_test.dart` | ladder search, intro wording matches enforced rules, intro flow |
| `dispute_test.dart` | voided status, Admin decision dialog |
| `widget_test.dart` | app-level flows: ladder, sign-in/sign-up, membership and email verification, challenges, score entry and confirmation, profiles, language switch, offline banner, account deletion, admin overview, 200 % text size |

`widget_test.dart` pumps the real `MukladderApp` through `_testApp(...)`,
overriding repositories and services with in-memory fakes (no Firebase).
The router is global, so tests that change tab return to **Ladder** at the
end or tap it at the start.

### Cloud Functions (`functions/*.test.js`, about 55 tests)

One test file per pure module: challenge eligibility and deadlines, ranking
engine, initial placement, inactivity, MoMo reference, points, push
messages, reminders and announcement validation, account deletion, dispute
decisions and the App Check switch.

### Security rules (`tests/rules/`, 39 tests)

Allowed and denied reads/writes for each role across `users`, push tokens,
`players`, ranking history, `challenges`, `results`, `rankings`, points,
announcements, audit and notifications, plus Storage photo rules. A useful
check when changing rules: deliberately loosen a rule and confirm a test
fails.

### End-to-end scripts (`scripts/`)

| Script | Checks |
|---|---|
| `smoke-test-emulator.js` (33 checks) | placement rules, unapproved player, direct-write denials, score validation, duplicate result, notifications, self-confirm blocked, ranking change and history, cooldown, idempotent confirm, deadline, push-token rules, announcements, email-verification gate, account deletion |
| `smoke-test-disputes.js` (17 checks) | dispute by opponent, Admin alert, non-Admin refused, reason required, void / correct / uphold, decide-once, audit, notifications, normal confirmation through the shared code |

They print `PASS`/`FAIL` lines and exit non-zero on failure.

## Writing tests

- **New rule?** Put it in a pure function and unit-test the boundaries
  (especially Kampala-time edges: 05:59/06:00, 19:59/20:00, midnight).
- **New screen?** Add a widget test with fakes; override the repository
  provider rather than touching Firebase. In Flutter tests
  `defaultTargetPlatform` is Android, so un-overridden repositories try to
  use Firebase.
- **New collection or client write?** Add allowed *and* denied cases in
  `tests/rules`.
- **New callable?** Add an emulator check to a smoke script.
- Off-screen widgets in long lists are not built; use
  `scrollUntilVisible(..., scrollable: find.byType(Scrollable).first)`.

## Manual checks still needed

- Real phone: calendar, share sheet, CSV export, QR scan from a second
  phone, push notifications, language switch.
- Deployed project: smoke test against real Firebase after deployment.
- Usability sessions with real players.

Record actual results in [PROGRESS.md](PROGRESS.md).
