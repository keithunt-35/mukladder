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
firebase emulators:start --project mukladder-4351c --host 0.0.0.0
node scripts/seed-real-mukladder-2026.js
```

The Emulator UI is [http://127.0.0.1:4000](http://127.0.0.1:4000). The script
creates Auth accounts and matching Firestore profiles. It is safe to rerun;
existing Auth accounts are reused.

Demo credentials:

| Account | Email | Password | Details |
| --- | --- | --- | --- |
| Ladder Admin | `kibirigedean@yahoo.com` / `admin@mukladder.test` | `admin123` | Official Admin (Dean Kibirige) |
| Player (Keith Tugume #4) | `tugumekeith022@gmail.com` | `player123` | Your official tournament profile |
| Player (Louis Tayebwa #1) | `tlruta@gmail.com` | `player123` | Reigning ladder champion |
| Pending applicant | `pending@mukladder.test` | `player123` | MoMo Ref: `MTN-UG-9842103` |
| Treasurer | `treasurer@mukladder.test` | `treasurer123` | Financial role |

These are emulator-only credentials. Do not use them against a production
Firebase project.

## Run on Android

For an Android emulator:

```bash
flutter run -d <android-emulator-id>
```

For the connected physical phone, find the Mac address and pass it at build
time:

```bash
ipconfig getifaddr en0
flutter run -d RZCY22C507B \
  --dart-define=FIREBASE_EMULATOR_HOST=<mac-lan-address>
```

The phone and Mac must be on the same Wi-Fi network. The emulator command must
listen on `0.0.0.0`; otherwise the phone cannot reach Firestore, Auth or
Functions.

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
then run the emulator steps above. The app's current `useEmulator` setting is
deliberate so demo activity cannot alter production data.

