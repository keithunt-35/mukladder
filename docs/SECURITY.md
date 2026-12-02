# Security and Privacy

MUKLadder treats the phone as untrusted. Anything that affects the official
ladder is decided by Cloud Functions using server time and data read on the
server; the Firestore and Storage security rules make sure a modified app
cannot bypass them. This document explains each layer.

## Threats considered

| Threat | Defence |
|---|---|
| A player moves themselves up the ladder | Clients can never write `rankings` or `rankingHistory`; only trusted functions do, in transactions |
| A player grants themselves Admin | `users.role` can only be `player` at sign-up and can never be changed by its owner |
| Challenges outside the rules or after hours | Clients cannot create challenges; `createChallenge` checks range, window, dates and cooldown with server time |
| Late or fake scores | Clients cannot create or confirm results; `submitMatchResult` enforces the 8 p.m. match-day deadline; the submitter cannot confirm their own score |
| An Admin quietly changing a score | Admins cannot edit results directly; dispute decisions go through `resolveDisputedResult` with a reason and an audit event |
| Reading other people's data | Profiles, results and notifications are readable only by their owners (and Admins where needed) |
| Fake accounts | Email verification is required before joining the ladder |
| Scripts calling the backend | App Check (Play Integrity) attests the real app; enforcement switch per [App Check](#app-check) |
| Leaked secrets | No service-account keys in the app or repository; signing keys and `.env` files are git-ignored |

## Roles

| Role | Assigned by | Can |
|---|---|---|
| `player` | sign-up (the only role a client may create) | use the ladder once approved |
| `admin` | project owner in the Firebase console (or a trusted script) | approve members, resolve disputes, announce, export, add points, read audit |
| `treasurer` | project owner | see payment status, export standings |

The app reads the role to decide which screens to show, but **every**
privileged function re-reads `users/{uid}.role` on the server.
"Approved member" means `users/{uid}.registrationStatus == 'approved'` (or
an older profile without that field).

## Firestore rules (summary)

Source: [`firestore.rules`](../firestore.rules). Tests:
[`tests/rules/firestore.rules.test.js`](../tests/rules/firestore.rules.test.js).

| Collection | Read | Client writes allowed |
|---|---|---|
| `users/{uid}` | owner, Admin | create own profile as an unapproved `player` with server timestamps; update only `displayName`, photo fields, `lastActivityAt` (server time), `updatedAt`; never delete |
| `users/{uid}/pushTokens/{token}` | owner | create/update with only `token`, `platform`, `updatedAt` (doc id = token, server time); delete own |
| `players/{id}` | owner, Admin, approved members | create own inactive profile; update only photo fields and `lastActivityAt`; Admin may delete |
| `players/{id}/rankingHistory/*` | approved members, Admin | none |
| `challenges/{id}` | the two players, Admin, Treasurer | **no create**; the challenged player may accept / decline / propose a date (only `status`, `respondedAt`, `alternativeDate`); the challenger may accept or decline a proposed date; Admin may update or delete |
| `results/{id}` | the two players, Admin, Treasurer | **no create**; the non-submitting player may change `submitted` → `disputed` (only status and review fields); **no Admin edits** |
| `rankings/{id}` | approved members, Admin | none |
| `notifications/{id}` | recipient | recipient may set `readAt` only |
| `playerPoints`, `playerPointEvents`, `announcements`, `auditEvents`, `system` | Admin | none |

Signed-out visitors can read nothing. Pending (unapproved) players cannot see
the member list, standings or ranking history.

## Storage rules

Source: [`storage.rules`](../storage.rules). Only
`profilePhotos/{uid}/profile.jpg` exists: any signed-in user may view it;
only its owner may upload (JPEG, at most 5 MB) or delete it.

## Cloud Functions

See [CLOUD_FUNCTIONS.md](CLOUD_FUNCTIONS.md). Every callable:

- rejects signed-out callers;
- re-reads the caller's role from Firestore for privileged actions;
- validates input with pure, tested functions;
- performs rule-sensitive changes in a transaction with server time;
- writes an audit event for privileged or ranking-changing actions.

## App Check

The app activates Firebase App Check at start-up (`lib/main.dart`):
**Play Integrity** in release builds (DeviceCheck on iOS) and the **debug
provider** in debug builds. Every callable is created with
`enforceAppCheck` taken from `ENFORCE_APP_CHECK` in `functions/.env`, which
is **off by default**, because enforcement locks out every client until the
app is registered.

To switch it on (after choosing the permanent app ID):

1. Firebase console → App Check → register the Android app with Play
   Integrity; add the debug token printed by debug builds for testers.
2. Copy `functions/.env.example` to `functions/.env`, set
   `ENFORCE_APP_CHECK=true`, and redeploy functions.
3. Enforce App Check for Firestore and Storage in the console.

On the emulator, a call without an App Check token is rejected with HTTP
401 when the switch is on (verified during development).

## Authentication

- Email and password via Firebase Auth.
- A verification email is sent at sign-up; `requestToJoinLadder` requires
  `email_verified`. The app refreshes the ID token after the user confirms.
- Password reset by email, with the same response whether or not the
  address has an account (no account enumeration).
- Signing out also removes the device's push token.

## Personal data

| Data | Where | Who can see it |
|---|---|---|
| Name, email, role, membership state | `users/{uid}` | the user, Admins |
| Display name, photo, activity, payment status flag | `players/{id}` | approved members, Admins |
| Profile photo | Storage | signed-in users |
| MTN MoMo transaction reference | `users` / `players` | the user, Admins |
| Match challenges and scores | `challenges`, `results` | the two players, Admins, Treasurer |
| Device push tokens | `users/{uid}/pushTokens` | the user (and functions) |
| Notifications | `notifications` | the recipient |

The app stores **no payment credentials** and processes no payments.

### Account deletion

Profile → *Delete account* calls `deleteMyAccount`, which removes the Auth
user, profile, push tokens, notifications and photo. Match records keep only
the anonymous user id so the ranking history stays auditable. A ranked
player's slot becomes *Former player* at the same position and the Admin is
notified, because the official rules do not say what should happen
(see [RULES_TRACEABILITY.md](RULES_TRACEABILITY.md)).

### Exports

Admin CSV exports may contain emails and payment references. Once shared,
the file is outside the app's access controls. Cells beginning with
`= + - @` are prefixed with an apostrophe so spreadsheets do not run them as
formulas.

## Secrets and configuration

| File | Purpose | Committed |
|---|---|---|
| `android/app/google-services.json`, `lib/firebase_options.dart` | public Firebase identifiers | yes (not secrets) |
| `functions/.env` | deployment settings such as `ENFORCE_APP_CHECK` | no (`.env.example` is) |
| `android/key.properties`, `*.jks`, `*.keystore` | release signing | never |
| service-account keys | not used | never |

## Reporting a problem

Report suspected vulnerabilities privately to the maintainers (open a GitHub
issue only for non-sensitive problems).
