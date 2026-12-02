# Data Model

This document lists every Firestore collection, its fields, who writes it
and how documents relate. Who may read and write each collection is in
[SECURITY.md](SECURITY.md); the functions that write them are in
[CLOUD_FUNCTIONS.md](CLOUD_FUNCTIONS.md).

Conventions:

- Timestamps are Firestore server timestamps unless noted.
- **Trusted** means written only by Cloud Functions (clients are denied by the
  security rules).
- User ids are Firebase Auth uids; `players/{id}` and `rankings/{id}` use the
  same id as the user (older seeded rows link with `userId` / `playerId`).

```mermaid
erDiagram
  users ||--|| players : "same id"
  users ||--o{ pushTokens : has
  players ||--o| rankings : "holds"
  players ||--o{ rankingHistory : "position changes"
  players ||--o{ challenges : "challenger / challenged"
  challenges ||--o| results : "one result"
  users ||--o{ notifications : receives
  results ||--o{ auditEvents : "decisions"
```

## Collections

### `users/{uid}`

Private account profile.

| Field | Type | Notes |
|---|---|---|
| `uid` | string | equals the document id |
| `displayName`, `email` | string | |
| `role` | `player` \| `admin` \| `treasurer` | clients may only create `player`; never changed by its owner |
| `status` | string | `active` |
| `registrationStatus` | `notRequested` \| `pending` \| `approved` | trusted after creation |
| `joinRequestStatus` | `notRequested` \| `requested` \| `paymentReported` \| `approved` | trusted after creation |
| `paymentStatus` | `pending` \| `reported` \| `paid` | a flag only |
| `paymentReference` | string | MTN MoMo reference reported by the player (a claim) |
| `joinRequestedAt`, `paymentReportedAt`, `approvedAt` | timestamp | trusted |
| `approvedBy` | uid | trusted |
| `photoUrl`, `photoStoragePath` | string | owner may update |
| `lastActivityAt` | timestamp | owner may set to server time only |
| `createdAt`, `updatedAt` | timestamp | |

Sub-collection **`users/{uid}/pushTokens/{token}`**: `token` (= id),
`platform`, `updatedAt`. Written by the owner's app; read by
`deliverPushNotification`; stale tokens deleted by it.

### `players/{playerId}`

Public ladder profile, visible to approved members.

| Field | Type | Notes |
|---|---|---|
| `userId` | uid | link to `users` |
| `displayName` | string | `Former player` after a ranked player deletes their account |
| `photoUrl`, `photoStoragePath` | string | owner may update |
| `active` | bool | trusted (`false` until approved) |
| `registrationStatus`, `joinRequestStatus`, `paymentStatus`, `paymentReference` | | mirror of the user's membership state, trusted |
| `lastActivityAt` | timestamp | server time |
| `lastChallengeAt` | timestamp | trusted, set on confirmed matches |
| `cooldownStartedAt` | timestamp | trusted, set on the winner (two-day cooldown) |
| `accountDeleted`, `deletedAt` | bool, timestamp | set when a ranked player deletes their account |
| `createdAt`, `updatedAt` | timestamp | |

Sub-collection **`players/{playerId}/rankingHistory/{entryId}`** (trusted):

| Field | Notes |
|---|---|
| `position` | position after the change |
| `previousPosition` | null when joining |
| `reason` | `joined`, `newPlayerPlaced`, `match`, `inactivity` |
| `sourceId` | result id or the joining player's id, when known |
| `effectiveAt` | timestamp |

Written in the same transaction as every ranking change; feeds the ranking
chart. Changes before 1 December 2026 were not recorded.

Profile photos themselves are in Storage at
`profilePhotos/{uid}/profile.jpg`.

### `rankings/{id}` (trusted)

| Field | Notes |
|---|---|
| `playerId` | the player (defaults to the document id) |
| `position` | 1 = top; positions are consecutive and unique |
| `previousPosition` | position before the latest change |
| `effectiveAt` | when the latest change took effect |
| `sourceResultId` | result that caused it, or null |
| `version` | incremented on every change |

The app shows weekly movement from `previousPosition` and `effectiveAt`.

### `challenges/{challengeId}`

| Field | Written by | Notes |
|---|---|---|
| `challengerId`, `challengedId` | `createChallenge` | uids |
| `type` | `createChallenge` | `normal` \| `god` |
| `status` | see below | `pending`, `accepted`, `rejected`, `alternativeDateProposed`, `completed`, `expired` |
| `proposedDate` | `createChallenge` / challenger accepting a new date | match day |
| `alternativeDate` | challenged player | proposed new date |
| `challengerPosition`, `challengedPosition` | `createChallenge` | positions at placement |
| `respondedAt` | players | server time |
| `resultId`, `resultSubmittedAt` | `submitMatchResult` | |
| `completedAt` | confirmation / dispute decision | |
| `resultVoided` | `resolveDisputedResult` (void) | true when the match was voided |
| `createdAt`, `updatedAt` | | |

Status transitions:

```mermaid
stateDiagram-v2
  [*] --> pending: createChallenge
  pending --> accepted: challenged accepts
  pending --> rejected: challenged declines
  pending --> alternativeDateProposed: challenged proposes a date
  alternativeDateProposed --> accepted: challenger accepts date
  alternativeDateProposed --> rejected: challenger declines
  accepted --> completed: result confirmed / dispute decided
  pending --> expired
  alternativeDateProposed --> expired
```

### `results/{resultId}`

| Field | Notes |
|---|---|
| `challengeId` | the challenge |
| `submittedBy` | uid of the submitting player |
| `score` | `"6-4, 3-6, 6-2"`, **challenger's games first**; corrected score after an Admin correction |
| `status` | `submitted`, `confirmed`, `disputed`, `voided` |
| `submittedAt` | server time |
| `reviewedBy`, `reviewedAt` | who confirmed/disputed, or the Admin who decided |
| `winnerSide`, `winnerId` | `challenger`/`challenged` and uid, after confirmation |
| `originalScore` | the submitted score when an Admin corrected it |
| `resolution` | `{ decision, reason, resolvedBy, resolvedAt }` after an Admin decision |
| `updatedAt` | |

```mermaid
stateDiagram-v2
  [*] --> submitted: submitMatchResult
  submitted --> confirmed: opponent confirms
  submitted --> disputed: opponent disputes
  disputed --> confirmed: Admin upholds or corrects
  disputed --> voided: Admin voids
```

### `notifications/{notificationId}` (trusted, recipient may set `readAt`)

| Field | Notes |
|---|---|
| `recipientId` | uid |
| `type` | see the list below |
| `title`, `body` | shown in the app and push |
| `entityId` | related challenge, result, user or announcement |
| `readAt` | set by the recipient |
| `createdAt` | |

Types: `ladderJoinRequested`, `ladderPaymentReported`, the approval notice (no type),
`matchResultSubmitted`, `matchResultConfirmed`, `matchResultDisputed`,
`matchResultResolved`, `matchResultVoided`, `matchReminder_dayBefore`,
`matchReminder_matchDay`, `matchReminder_resultDue`, `announcement`,
`playerAccountDeleted`. Reminder ids are
`reminder_{kind}_{challengeId}_{uid}` so a retried job never duplicates.

### `announcements/{announcementId}` (trusted, Admin-readable)

`title`, `body`, `sentBy`, `recipientCount`, `createdAt`.

### `playerPoints/{playerId}` and `playerPointEvents/{requestId}` (trusted, Admin-readable)

`playerPoints`: `playerId`, `totalPoints`, `createdAt`, `updatedAt`,
`updatedBy`. `playerPointEvents`: one immutable record per award, keyed by
the client's request id (retries are harmless). Points never change ladder
positions.

### `auditEvents/{eventId}` (trusted, Admin-readable)

| Field | Notes |
|---|---|
| `actorId`, `actorRole` | who acted |
| `eventType` | `ladderJoinRequested`, `ladderPaymentReported`, `registrationApproved`, `playerPointsAdded`, `matchResultConfirmed`, `disputeResolvedUpheld`, `disputeResolvedCorrected`, `disputeResolvedVoid`, `inactivityDropsApplied`, `announcementSent`, `accountDeleted` |
| `entityType`, `entityId` | what it concerned |
| `before`, `after` | relevant state, including positions |
| `reason` | why |
| `createdAt` | |

### `system/ladderState` (trusted, Admin-readable)

`revision` (incremented on every ranking change) and `updatedAt`.

## Pure Dart models

| Model | File | Purpose |
|---|---|---|
| `AppUser`, `AppRole` | `auth/domain/app_user.dart` | signed-in user and role |
| `Player`, `PaymentStatus` | `players/domain/player.dart` | public profile |
| `RankingEntry` | `ladder/domain/ranking_entry.dart` | position, previous position, weekly movement |
| `Challenge`, `ChallengeType`, `ChallengeStatus` | `challenges/domain/challenge.dart` | with allowed transitions |
| `ChallengeRules` | `challenges/domain/challenge_rules.dart` | instant client-side feedback (the server decides) |
| `MatchResult`, `ResultStatus` | `results/domain/match_result.dart` | with allowed transitions |
| `MatchScore` | `results/domain/match_score.dart` | score parsing and winner |
| `PlayerMatchHistoryEntry`, `PlayerStats`, `HeadToHead` | `results/domain/` | match history and record |
| `RankingHistoryPoint` | `players/domain/ranking_history_point.dart` | chart points |
| `AppNotification` | `notifications/domain/notification.dart` | alerts |
| `DisputedResult`, `DisputeDecision` | `disputes/domain/disputed_result.dart` | Admin dispute queue |
| `CsvTable`, export rows | `exports/domain/csv_export.dart` | CSV exports |
| `MatchCalendarEntry` | `challenges/domain/match_calendar_entry.dart` | calendar events |
| `OnboardingPage` | `onboarding/domain/onboarding_pages.dart` | intro content |

`ProvisionalRankingCalculator` and `WalkoverAdjudicator` are local,
non-authoritative helpers kept for tests and demonstrations.

## Validation rules worth knowing

- Scores: one or more sets `a-b` (the app offers up to five), non-negative
  whole numbers, no tied sets, and a clear winner in sets.
- MTN MoMo reference: 4–80 letters, digits or dashes.
- Announcement title ≤ 80, body ≤ 500 characters; dispute reason 5–500.
- Ladder positions must be consecutive and unique before any trusted change.
- Payment information is a status flag; no payment credentials are stored.
