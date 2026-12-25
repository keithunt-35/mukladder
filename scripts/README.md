# Emulator scripts

Node scripts for seeding the **local Firebase emulators** and checking the
app end to end. They use `firebase-admin` from `functions/node_modules`
(run `cd functions && npm ci` once). **Emulator-only: never point them at a
real Firebase project.**

| Script | Purpose |
|---|---|
| `create-test-users.js` | Verified demo accounts (Admin, Treasurer, four players, one pending) and a small ladder. Safe to rerun. |
| `seed-real-mukladder-2026.js` | The 2026 season snapshot (25 players, scores, fixtures) for a realistic demo. |
| `add-test-data.js` | Firestore-only ladder rows (no logins). |
| `smoke-test-emulator.js` | 33 end-to-end checks: challenges, results, confirmation, rankings, history, cooldown, deadlines, rules denials, announcements, email verification, account deletion. Needs the 6 a.m.–8 p.m. Kampala placement window. |
| `smoke-test-disputes.js` | 17 checks for the Admin dispute workflow and confirmation. Works at any time. |

Each smoke script prints `PASS`/`FAIL` lines and exits non-zero on failure.

## Run the whole app on this computer

`simulate.js` does every step below in one command: starts the Firebase
emulators (or reuses running ones), seeds them, boots an Android virtual
device (or reuses a running one) and runs `flutter run` on it.

```bash
node scripts/simulate.js                  # demo accounts (create-test-users.js)
node scripts/simulate.js --seed=season    # seed-real-mukladder-2026.js
node scripts/simulate.js --seed=none      # keep existing emulator data
node scripts/simulate.js --avd=Pixel_10a  # pick the virtual device
node scripts/simulate.js --device=emulator-5556
node scripts/simulate.js -- --profile     # extra flutter run flags
```

Quitting the app (`q` or Ctrl+C) stops the Firebase emulators it started;
the Android emulator stays open so the next run is faster. The Firebase
emulator log is written to `build/simulate/firebase-emulators.log`.
The quickest way to run one is with throw-away emulators:

```bash
firebase emulators:exec --project mukladder-4351c --only auth,firestore,functions \
  "node scripts/create-test-users.js && node scripts/smoke-test-emulator.js"
```

## Start the Firebase Emulator Suite

From the repository root (wherever your clone lives):

```bash
firebase emulators:start --project mukladder-4351c
```

UI: http://127.0.0.1:4000

Ports:
- Auth `9099`
- Firestore `8080`
- Functions `5001`
- Storage `9199`

## Seed official 13th MUK Ladder 2026 Season (Recommended for Live Demo)

With emulators running:

```bash
node scripts/seed-real-mukladder-2026.js
```

Seeds all 25 official tournament players as of Week 10 Day 3 (11 November 2026),
including Keith Tugume (#4), Louis Tayebwa (#1), Dean Kibirige (Admin), match histories,
scores (2–22), and upcoming fixtures.

Demo Logins:
- **Ladder Admin:** `kibirigedean@yahoo.com` or `admin@mukladder.test` (password: `admin123`)
- **Player (Keith Tugume #4):** `tugumekeith022@gmail.com` (password: `player123`)
- **Player (Louis Tayebwa #1):** `tlruta@gmail.com` (password: `player123`)
- **Treasurer:** `treasurer@mukladder.test` (password: `treasurer123`)
- **Pending Joiner:** `pending@mukladder.test` (password: `player123`, MoMo Ref: `MTN-UG-9842103`)

## Seed sign-in users (basic synthetic fallback)

With emulators running:

```bash
node scripts/create-test-users.js
```

Creates Auth + Firestore users:

| Role | Email | Password |
|---|---|---|
| Admin | `admin@mukladder.test` | `admin123` |
| Treasurer | `treasurer@mukladder.test` | `treasurer123` |
| Player 1 | `player1@mukladder.test` | `player123` |
| Player 2 | `player2@mukladder.test` | `player123` |
| Player 3 | `player3@mukladder.test` | `player123` |
| Player 4 | `player4@mukladder.test` | `player123` |
| Pending | `pending@mukladder.test` | `player123` |

## Optional Firestore-only seed

```bash
node scripts/add-test-data.js
```

## Flutter app

Debug builds connect to the emulators by default (`lib/emulator_config.dart`)
and point Android emulator traffic at `10.0.2.2` (your Mac). No source edit is
needed to switch.

Physical phone: pass your Mac LAN IP at launch with
`--dart-define=FIREBASE_EMULATOR_HOST=<mac-lan-address>`. The phone and Mac
must share a network, and the emulator suite must listen on `0.0.0.0`.

To run a debug build against the deployed Firebase project instead:

```bash
flutter run --dart-define=USE_FIREBASE_EMULATOR=false
```

Release builds never use the emulators.

## Dispute workflow test

Seeds its own matches, so it runs at any time of day:

```bash
firebase emulators:exec --project mukladder-4351c --only auth,firestore,functions \
  "node scripts/create-test-users.js && node scripts/smoke-test-disputes.js"
```

The main `smoke-test-emulator.js` places real challenges and so only passes
between 6 a.m. and 8 p.m. Kampala time.
