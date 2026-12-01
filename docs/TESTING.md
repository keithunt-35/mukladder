# Testing Guide

## Local checks

From the repository root:

```text
flutter pub get
dart format --output=none --set-exit-if-changed .
flutter analyze
flutter test
```

Cloud Functions unit tests:

```text
cd functions && npm test
```

Security-rules tests (starts and stops the Firestore and Storage emulators;
needs Java):

```text
cd tests/rules && npm install && npm test
```

End-to-end emulator smoke test (start the emulators and seed first):

```text
firebase emulators:start --project mukladder-4351c
node scripts/create-test-users.js
node scripts/smoke-test-emulator.js
```

Run the smallest relevant command while developing, then run all applicable
checks before completing a feature. Record actual outcomes in
[PROGRESS.md](PROGRESS.md).

## Test layers

- **Unit tests:** Pure Dart domain models, validation and rule-engine
  calculations. These must not require Flutter rendering or live Firebase.
- **Widget tests:** Screens, loading/empty/error states and user interactions
  using fakes.
- **Integration tests:** Authentication and challenge-to-ranking flows against
  Firebase emulators where feasible.
- **Security tests:** Firestore rules must cover both permitted and forbidden
  reads/writes for Player, Admin and Treasurer roles.

## Important scenarios

Test deadline boundaries in `Africa/Kampala`, duplicate/retried scheduled jobs,
invalid state transitions, concurrent ranking changes, stale offline data,
rejected writes and unauthorized role/ranking mutations.

## Current baseline

- Flutter: domain, presentation-helper and widget tests (including a 200%
  text-scale layout check).
- Cloud Functions: pure rule and planning modules (`functions/*.test.js`).
- Security rules: `tests/rules` (Firestore and Storage), also run in CI.
- Emulator smoke test: `scripts/smoke-test-emulator.js` (manual).
- Not yet automated: on-device integration tests.
