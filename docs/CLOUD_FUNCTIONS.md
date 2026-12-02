# Cloud Functions Reference

All trusted server logic lives in [`functions/index.js`](../functions/index.js)
(Cloud Functions v2, Node 22, region `us-central1`). Rule logic is kept in
small pure modules beside it, each with a `*.test.js` file:

| Module | Pure logic |
|---|---|
| `challenge_eligibility.js` | challenge placement (range, 6 a.m.–8 p.m., 1–3 days ahead, cooldown) and the 8 p.m. result deadline |
| `ranking_engine.js` | winner from a score; new positions after a match |
| `initial_ladder_position_plan.js` | inserting a newly approved player |
| `inactivity_plan.js` | provisional Rule 10 inactivity drops |
| `membership_flow.js` | MTN MoMo reference format |
| `player_points_plan.js` | manual point totals |
| `push_delivery.js` | push message building and stale-token clean-up |
| `reminder_plan.js` | match reminders and announcement validation |
| `account_deletion.js` | what self-service deletion may do |
| `dispute_resolution.js` | validating the Admin's dispute decision |
| `app_check.js` | whether callables enforce App Check |

Time calculations use **Africa/Kampala** (UTC+3, no daylight saving).

## Conventions

- **Callable functions** are called from the app with
  `FirebaseFunctions.instance.httpsCallable(name)`. They receive
  `request.auth` (the signed-in user) and `request.data`.
- Errors are `HttpsError`s with a code and a human-readable message that the
  app shows as-is:
  `unauthenticated`, `permission-denied`, `invalid-argument`, `not-found`,
  `failed-precondition`, `already-exists`.
- **Roles are always read from Firestore** (`users/{uid}.role`) on the server,
  never from the request.
- Rule-sensitive writes happen inside **Firestore transactions**.
- Every privileged action writes an **`auditEvents`** document.
- Every function that creates a `notifications` document also causes a push
  notification through `deliverPushNotification`.
- **App Check:** all callables use `CALLABLE_OPTIONS`
  (`{ enforceAppCheck: ENFORCE_APP_CHECK === 'true' }`), off by default; see
  [SECURITY.md](SECURITY.md#app-check).

---

## Membership

### `requestToJoinLadder` (callable)

| | |
|---|---|
| Caller | Signed-in player with a **verified email** |
| Input | none |
| Checks | user and player profiles exist, role `player`, not already approved or active |
| Effects | sets `joinRequestStatus: requested` and registration pending on `users` and `players`; one notification per Admin (`ladderJoinRequested`); audit event |
| Returns | `{ requested: true, duplicate }` (repeat calls are harmless) |
| Errors | `failed-precondition` if the email is unverified or the profile is invalid |

### `reportLadderPayment` (callable)

| | |
|---|---|
| Caller | Signed-in player who has requested to join |
| Input | `{ transactionReference }`: 4–80 letters, digits or dashes |
| Effects | stores the reference, `joinRequestStatus: paymentReported`; Admin notifications (`ladderPaymentReported`); audit event |
| Returns | `{ reported: true, duplicate }` |
| Note | The reference is a **claim**, not proof of payment. |

### `approvePlayerRegistration` (callable, Admin)

| | |
|---|---|
| Input | `{ userId, initialPosition, paymentVerified: true }` |
| Checks | caller is Admin; payment was reported; `paymentVerified` is true; the player has no position; current positions are consecutive; the position is within 1…(players + 1) |
| Effects | in one transaction: inserts the ranking at `initialPosition` and moves later players down one; marks payment paid and membership approved/active; writes `rankingHistory` (`joined`, `newPlayerPlaced`); bumps `system/ladderState.revision`; notifies the player; audit event |
| Returns | `{ approved: true, initialPosition }` |

## Challenges and results

### `createChallenge` (callable)

| | |
|---|---|
| Input | `{ challengedId, type: 'normal' \| 'god', proposedDate: ISO string }` |
| Checks | approved member; both players ranked; target ranked above; Normal: at most **four** places above; sent **06:00–20:00**; match day **tomorrow to three days ahead**; winner **two-day cooldown** (from `players.cooldownStartedAt`) |
| Effects | creates `challenges/{id}` with status `pending` and both players' positions at placement |
| Returns | `{ challengeId }` |
| Errors | `permission-denied` (not approved), `failed-precondition` with the specific rule message |

Accepting, declining and proposing a new date are **client writes** that the
security rules restrict to exactly those fields and transitions.

### `submitMatchResult` (callable)

| | |
|---|---|
| Input | `{ challengeId, score }`, score like `"6-4, 3-6, 6-2"` (challenger first) |
| Checks | caller is a participant; challenge `accepted`; no result yet; score valid with a clear winner; received **on match day before 20:00** |
| Effects | creates `results/{id}` (`submitted`), links it to the challenge, notifies the opponent (`matchResultSubmitted`) |
| Returns | `{ resultId }` |
| Errors | `already-exists` for a second result; `failed-precondition` after the deadline |

### `confirmMatchResult` (callable)

| | |
|---|---|
| Input | `{ resultId }` |
| Checks | result `submitted`; challenge `accepted`; caller is the **opponent** (not the submitter); positions valid and unique |
| Effects | `applyMatchOutcome` (below) |
| Returns | `{ confirmed: true, duplicate: false, winner, winnerId, positions }`; repeating returns `{ confirmed: true, duplicate: true }` |

### `applyMatchOutcome` (shared helper, not exported)

Used by `confirmMatchResult` and by `resolveDisputedResult` (uphold/correct),
so a ranking change is always computed the same way. In the calling
transaction it:

1. finds the winner from the score (`calculateMatchWinner`);
2. computes new positions (`calculateNewRankings`: a Normal-challenge winner
   who was lower takes the higher position and those in between move down);
3. updates every changed `rankings` document (`position`,
   `previousPosition`, `effectiveAt`, `sourceResultId`, `version + 1`) and
   appends `players/{id}/rankingHistory` (`reason: 'match'`);
4. stamps `lastChallengeAt` on both players and `cooldownStartedAt` on the
   winner;
5. sets the result `confirmed` (with `score`, `winnerSide`, `winnerId`,
   reviewer) and the challenge `completed`;
6. increments `system/ladderState.revision`;
7. creates the notifications given by the caller;
8. writes an audit event with before/after positions.

## Disputes

### `notifyAdminsOfDispute` (Firestore trigger)

`onDocumentUpdated('results/{resultId}')`: when a result's status changes to
`disputed`, creates a `matchResultDisputed` notification for every Admin.

### `resolveDisputedResult` (callable, Admin)

| | |
|---|---|
| Input | `{ resultId, decision: 'uphold' \| 'correct' \| 'void', reason, correctedScore? }` |
| Checks | caller is Admin; reason 5–500 characters; result `disputed`; challenge still `accepted`; for `correct`, a valid score with a clear winner |
| uphold / correct | `applyMatchOutcome` with the submitted or corrected score; the result keeps `resolution` and, when corrected, `originalScore`; players get `matchResultResolved` |
| void | result `voided`, challenge `completed` with `resultVoided: true`, **no ranking change**; players get `matchResultVoided` |
| Audit | `disputeResolvedUpheld`, `disputeResolvedCorrected` or `disputeResolvedVoid`, with the reason |
| Returns | `{ resolved: true, decision, ... }` |

## Scheduled jobs

| Function | Schedule (Africa/Kampala) | What it does |
|---|---|---|
| `applyInactivityDrops` | every day 00:15 | **Provisional Rule 10**: one position down per full seven days without a challenge; updates rankings, history (`inactivity`), ladder revision and audit. Wording awaits confirmation. |
| `sendMatchReminders` | 07:00, 17:00, 18:00 (`0 7,17,18 * * *`) | 07:00 *Match day*, 17:00 *Submit your score* (only if no result), 18:00 *Match tomorrow*; to both players. Notification ids `reminder_{kind}_{challengeId}_{uid}` make retries safe. |

One job handles all reminders so the project uses two Cloud Scheduler jobs
(three are free per billing account).

## Notifications and push

### `deliverPushNotification` (Firestore trigger)

`onDocumentCreated('notifications/{id}')`: sends the notification to every
token in `users/{recipientId}/pushTokens` with `sendEachForMulticast`, and
deletes tokens that FCM reports as invalid.

### `sendAnnouncement` (callable, Admin)

| | |
|---|---|
| Input | `{ title, body }` (title ≤ 80, body ≤ 500 characters, trimmed) |
| Effects | one `announcement` notification for every approved, active member (batches of 400); an `announcements` document; audit event |
| Returns | `{ announcementId, recipientCount }` |

## Accounts and points

### `deleteMyAccount` (callable)

| | |
|---|---|
| Caller | any signed-in user, for their own account |
| Refuses | open challenges (`pending`, `accepted`, `alternativeDateProposed`); the only Admin |
| Removes | push tokens, the user's notifications, `profilePhotos/{uid}/` in Storage, `users/{uid}`, the Auth user |
| Unranked player | `players/{uid}` deleted |
| Ranked player | `players/{uid}` replaced by an anonymous *Former player* entry (inactive); **position unchanged**; Admins notified (`playerAccountDeleted`) |
| Audit | `accountDeleted` |
| Returns | `{ deleted: true, rankingPositionKept }` |

### `addPlayerPoints` (callable, Admin)

| | |
|---|---|
| Input | `{ requestId, playerId, points, reason }`: positive whole points, a reason, and a client-generated request id |
| Effects | updates `playerPoints/{playerId}`; appends `playerPointEvents/{requestId}`; audit. Repeating a `requestId` is harmless. |
| Returns | `{ totalPoints, duplicate }` |
| Note | Points never change ladder positions. |

---

## Running and testing locally

```bash
cd functions
npm ci
npm test                      # pure modules (node:test)
firebase emulators:start --project mukladder-4351c   # from the repo root
```

The Functions emulator reads `functions/.env.local` (git-ignored) if you
want to try settings such as `ENFORCE_APP_CHECK=true`. Scheduled functions
are not triggered by the emulator; their logic is covered by unit tests.
End-to-end checks: `scripts/smoke-test-emulator.js` and
`scripts/smoke-test-disputes.js` (see [TESTING.md](TESTING.md)).

## Adding a function

1. Put the rule in a pure module with tests (`npm test`).
2. Export the function from `index.js` with `CALLABLE_OPTIONS`, re-read
   roles from Firestore, use a transaction for anything rule-sensitive,
   write an audit event, and return a small result object.
3. Tighten `firestore.rules` if clients previously wrote that data, and add
   a test in `tests/rules`.
4. Add an emulator check to a smoke script.
5. Document it here and record the decision in [DECISIONS.md](DECISIONS.md).
