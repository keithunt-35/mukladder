# Class presentation demo

This runbook demonstrates real Auth and Firestore data. The ladder is not
hardcoded in the Flutter UI: the seed script writes users, player profiles and
ranking documents to the Firebase Emulator, and the app listens to those
collections.

## Recommended demo flow

1. Start the Firebase Emulator Suite.
2. Seed the demo accounts and ladder.
3. Run the Android app against the emulator.
4. Sign in as `player1@mukladder.test` and show the live ladder.
5. Register a new player account, then use **Join Ladder** and enter a
   demonstration payment reference such as `DEMO-2026-001`.
6. Sign out and sign in as `admin@mukladder.test`.
7. Open the Admin workspace, review the pending player, and approve them only
   after checking **I verified this payment externally**. Assign a position.
8. Return to **Ladder**. The new player appears from Firestore and the
   positions update without changing Flutter code.

The payment reference is only a demo claim. The app does not collect or verify
money. Never use a real payment reference for a classroom demonstration.

## Start the local database

From the repository root, use a terminal where `node` and the Firebase CLI
are working:

```bash
firebase emulators:start --project mukladder-4351c
node scripts/create-test-users.js
node scripts/smoke-test-emulator.js
```

The Emulator UI is [http://127.0.0.1:4000](http://127.0.0.1:4000). The seed
script creates Auth accounts and matching Firestore profiles. It is safe to
rerun; existing Auth accounts are reused. The smoke test plays one full
challenge → result → confirmation round on the seeded ladder and checks the
server-side rejections and security rules; run it on a freshly seeded
emulator, because it changes the ladder order.

If the first start stalls or fails while "downloading" an emulator, the
download was interrupted. Fetch the file shown in the message with a
resumable download into `~/.cache/firebase/emulators/` (URLs and checksums
are in the Firebase CLI's `downloadableEmulatorInfo.json`), then start again.

Demo credentials:

| Account | Email | Password |
| --- | --- | --- |
| Admin | `admin@mukladder.test` | `admin123` |
| Player | `player1@mukladder.test` | `player123` |
| Pending player | `pending@mukladder.test` | `player123` |

These are emulator-only credentials. Do not use them against a production
Firebase project.

## Run on Android

For an Android emulator:

```bash
flutter run -d <android-emulator-id>
```

For a connected physical phone, find the Mac address and pass it at build
time. This is required for both Android and iPhone:

```bash
ipconfig getifaddr en0
flutter run -d RZCY22C507B \
  --dart-define=FIREBASE_EMULATOR_HOST=<mac-lan-address>
```

The phone and Mac must be on the same Wi-Fi network, and the emulators must
listen on all interfaces; otherwise the phone cannot reach Firestore, Auth or
Functions. Firebase CLI 15 has no `--host` flag: temporarily add
`"host": "0.0.0.0"` to each emulator (`auth`, `functions`, `firestore`,
`storage`) in `firebase.json`, and remove it after the demo so the emulators
are not exposed on other networks.

## What to explain

- **Auth:** registration creates a Firebase Auth account.
- **Firestore:** the registration creates `users/{uid}` and
  `players/{uid}` documents.
- **Approval:** the Admin callable function verifies the reported payment,
  assigns the initial position and shifts later positions transactionally.
- **Live UI:** the ladder listens to `rankings` and `players` snapshots, so
  changes appear without a rebuild or hardcoded list.
- **Security:** the client cannot write official ranking documents or grant
  itself an Admin role.

## If local Firebase tooling is blocked

Do not present an unverified production database as a demo database. First
repair the local Node/Firebase CLI installation or use another team computer,
then run the emulator steps above. Debug builds use the emulators by default
so demo activity cannot alter production data; only
`--dart-define=USE_FIREBASE_EMULATOR=false` switches a debug build to the
deployed project.
