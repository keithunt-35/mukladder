# Cloud Functions

The trusted backend of MUKLadder: every rule-sensitive change (placing
challenges, recording and confirming results, moving players, approving
members, resolving disputes) happens here, using server time in
Africa/Kampala.

- **Runtime:** Node 22, Cloud Functions v2 (`firebase-functions` 7,
  `firebase-admin` 14).
- **Entry point:** [`index.js`](index.js), which exports every function.
- **Rules:** small pure modules (`*.js`) with unit tests (`*.test.js`) using
  Node's built-in `node:test`.

Full reference, function by function:
[docs/CLOUD_FUNCTIONS.md](../docs/CLOUD_FUNCTIONS.md).

## Layout

| File | What it holds |
|---|---|
| `index.js` | callable functions, Firestore triggers, scheduled jobs, the shared `applyMatchOutcome` ranking transaction |
| `challenge_eligibility.js` | placement rules and the 8 p.m. result deadline |
| `ranking_engine.js` | winner from a score; new positions after a match |
| `initial_ladder_position_plan.js` | placing a newly approved player |
| `inactivity_plan.js` | provisional Rule 10 inactivity drops |
| `membership_flow.js` | MTN MoMo reference validation |
| `player_points_plan.js` | manual points |
| `push_delivery.js` | push messages and stale-token removal |
| `reminder_plan.js` | match reminders, announcement validation |
| `account_deletion.js` | self-service deletion policy |
| `dispute_resolution.js` | Admin dispute decision validation |
| `app_check.js` | the `ENFORCE_APP_CHECK` switch |
| `.env.example` | template for `functions/.env` (git-ignored) |

## Commands

```bash
npm ci          # install
npm test        # unit tests for every pure module
```

From the repository root:

```bash
firebase emulators:start --project mukladder-4351c        # local run
firebase deploy --only functions,firestore:rules,storage   # owner only
```

Deploy functions and rules together. Scheduled jobs need the Blaze plan
(Cloud Scheduler).

## Settings

Copy `.env.example` to `.env` for a deployment (or `.env.local` for the
emulator). Currently one setting:

| Variable | Default | Effect |
|---|---|---|
| `ENFORCE_APP_CHECK` | `false` | `true` makes every callable reject requests without a valid App Check token. Turn on only after registering the app for App Check. |

No secrets belong in these files.

## Writing a new function

1. Put the logic in a pure module and test it.
2. Export the function with `CALLABLE_OPTIONS`; re-read the caller's role
   from Firestore; validate input; use a transaction; write an audit event.
3. Update `firestore.rules` and `tests/rules` if clients wrote that data
   before.
4. Add an emulator check in `scripts/`.
5. Document it in `docs/CLOUD_FUNCTIONS.md` and record an ADR.
