# MUKLadder Architecture

This document explains how the app and backend are organised, how data
flows, and where each feature lives. Function-level details are in
[CLOUD_FUNCTIONS.md](CLOUD_FUNCTIONS.md); collections and fields are in
[DATA_MODEL.md](DATA_MODEL.md); the security layers are in
[SECURITY.md](SECURITY.md).

## Principles

1. **The server is authoritative.** Rankings, deadlines, roles and every
   other rule-sensitive change are decided by Cloud Functions in
   transactions using server time. The app may predict an outcome for quick
   feedback, but never writes it.
2. **Rules are pure functions.** Each ladder rule lives in a pure Dart class
   (`lib/features/*/domain`) and/or a pure JavaScript module
   (`functions/*.js`) with unit tests and no Firebase or Flutter imports.
3. **Feature-first structure.** Each feature owns its presentation,
   application (state), domain and data layers.
4. **Never invent a rule.** Unclear behaviour is recorded in
   [RULES_TRACEABILITY.md](RULES_TRACEABILITY.md) and left to the Ladder
   Admin.
5. **Auditable.** Ranking changes append ranking history; privileged actions
   append audit events.
6. **Free and open-source first,** keeping Firebase for the backend
   (ADR-012).

## System overview

```mermaid
flowchart TB
  subgraph App["Flutter app"]
    P[presentation] --> A[application / Riverpod]
    A --> D[domain / pure rules]
    A --> R[data / repositories]
  end
  R -->|snapshots, narrow writes| FS[(Firestore)]
  R -->|httpsCallable| CF[Cloud Functions]
  R --> ST[(Storage)]
  R --> AU[Auth]
  R --> AC[App Check]
  CF -->|transactions| FS
  CF --> MSG[FCM]
  SCH[Cloud Scheduler] --> CF
  FS -->|triggers| CF
```

| Firebase product | Used for |
|---|---|
| Auth | email/password accounts, email verification, password reset |
| Firestore | all app data, live snapshots, offline cache |
| Cloud Functions | every trusted mutation, triggers and scheduled jobs |
| Storage | profile photos |
| Cloud Messaging | push notifications |
| App Check | proving requests come from the real app |
| Cloud Scheduler | inactivity drops (00:15) and match reminders (07:00, 17:00, 18:00) |

## The Flutter app

### Start-up (`lib/main.dart`)

1. Registers the Inter font licence.
2. On Android and iOS: initialises Firebase, points it at the local
   emulators in debug builds (`lib/emulator_config.dart`), activates App
   Check and initialises Firebase Messaging.
3. Runs `MukladderApp` inside a Riverpod `ProviderScope`.

### App shell (`lib/app/`)

| File | Role |
|---|---|
| `app.dart` | `MukladderApp`: themes, language, localisation delegates, the onboarding gate, activity heartbeat (server timestamp on sign-in, resume and every five minutes), push-token registration, and the `GoRouter` |
| `app_shell.dart` | bottom navigation (Ladder, Challenges, Alerts, Profile) with action and unread badges, and the offline banner |
| `app_brand.dart` | logo lock-up |
| `theme/` | design tokens (`AppColors`, `AppSpacing`, `AppRadii`) and light/dark Material 3 themes using Inter |
| `presentation/` | shared widgets and helpers: status chips and labels, friendly dates, empty states, match-date picker, offline banner, sign-in/role-denied screens |
| `platform/` | `DeviceActions` (share sheet, calendar, file sharing) and connectivity |
| `localization/` | chosen language (saved on the phone) and English fallbacks for Luganda Material strings |

### Routes

| Path | Screen | Notes |
|---|---|---|
| `/ladder` | Ladder | tab 1 (initial) |
| `/profile` | Profile | tab 2 |
| `/challenges` | Challenges | tab 3 |
| `/notifications` | Alerts | tab 4 |
| `/players/:playerId` | Player profile | pushed from the ladder |
| `/admin` | Admin workspace | role-guarded on screen and on the server |
| `/treasurer` | Treasurer workspace | role-guarded |
| `/join` | Sign-up | target of `mukladder://app/join` (QR code) |

The four tabs use a `StatefulShellRoute`. Signed-out users see the sign-in
screen in place of each tab.

### Layers inside a feature

```text
features/<feature>/
  domain/        models and pure rules; no Flutter widgets, no Firebase
  data/          repositories: Firestore / Functions implementations,
                 plus in-memory or empty ones for tests and non-Android
  application/   Riverpod providers wiring repositories to the UI
  presentation/  screens and widgets
```

Repository providers choose the Firebase implementation on Android and an
in-memory or empty one elsewhere; widget tests override providers with
fakes.

### State management

Riverpod 3: `Provider` for services and repositories, `StreamProvider` for
live Firestore data (rankings, challenges, notifications, disputes),
`FutureProvider` for one-off reads (match history, ranking history, email
verification), `Notifier` for small local settings (language, onboarding).

## Feature guide

| Feature | What it does | Key files |
|---|---|---|
| `auth` | sign-in, sign-up with photo, password reset, email verification, account deletion, role check at sign-in | `auth_screen.dart`, `firebase_auth_service.dart`, `user_profile_repository.dart`, `auth_providers.dart` |
| `membership` | join request, MoMo reference, verify-email step | `membership_card.dart`, `membership_application_repository.dart` |
| `ladder` | live standings, hero card, search, share, challenge entry points | `ladder_screen.dart`, `firestore_ranking_repository.dart`, `ranking_entry.dart`, `ranking_search.dart`, `standings_share_text.dart` |
| `challenges` | placing, answering and listing challenges; score entry; calendar export | `challenges_screen.dart`, `challenge_sections.dart`, `challenge_rules.dart`, `firestore_challenge_repository.dart`, `match_calendar_entry.dart` |
| `results` | score format, submission, confirmation, match history, player record | `match_score.dart`, `firestore_result_repository.dart`, `player_stats.dart`, `firestore_player_match_history_repository.dart` |
| `players` | own profile, other players' profiles, photos, ranking-history chart | `profile_screen.dart`, `player_profile_screen.dart`, `player_insights.dart`, `ranking_history_repository.dart` |
| `notifications` | in-app list, push setup, device tokens | `notifications_screen.dart`, `firebase_messaging_service.dart`, `push_token_repository.dart` |
| `admin` | Admin dashboard, membership queue, points, announcements, Treasurer screen | `admin_screen.dart`, `admin_summary_card.dart`, `announcement_card.dart`, `treasurer_screen.dart` |
| `disputes` | Admin dispute queue and decision dialog | `dispute_queue_card.dart`, `dispute_repository.dart` |
| `exports` | CSV encoding and export menu | `csv_export.dart`, `export_menu.dart`, `admin_export_repository.dart` |
| `invites` | join QR code and `/join` route | `invite_card.dart`, `join_screen.dart`, `join_link.dart` |
| `onboarding` | first-launch tour and *How the ladder works* | `onboarding_pages.dart`, `onboarding_screen.dart` |
| `audit` | reading audit events (Admin) | `firestore_audit_repository.dart` |

## Key flows

### Membership

```mermaid
sequenceDiagram
  participant P as Player
  participant CF as Functions
  participant Ad as Admin
  P->>P: sign up (verification email sent)
  P->>CF: requestToJoinLadder (needs verified email)
  CF-->>Ad: alert "New membership request"
  P->>CF: reportLadderPayment(MoMo reference)
  CF-->>Ad: alert "Payment reported"
  Ad->>CF: approvePlayerRegistration(position, verified)
  CF->>CF: insert at position, shift others, history, audit
  CF-->>P: "You have joined the ladder at position N"
```

### Challenge to ranking

See the sequence in the [README](../README.md#how-it-works). Placement and
result submission are callables; responding to a challenge and disputing a
score are narrow client writes allowed by the rules; confirmation and Admin
dispute decisions share `applyMatchOutcome`.

### Disputes

The opponent disputes → `notifyAdminsOfDispute` alerts Admins → the Admin
decides in the workspace → `resolveDisputedResult` upholds, corrects (ladder
updates) or voids (no change), notifies both players and audits.

### Notifications

Functions create `notifications` documents → the app's Alerts tab listens to
them → `deliverPushNotification` sends each to the recipient's devices. The
app registers its FCM token in `users/{uid}/pushTokens` after sign-in and
removes it on sign-out.

## Offline behaviour

Firestore's built-in cache serves previously loaded data and queues allowed
writes. The app shows a banner when the phone has no network
(connectivity_plus). Callable functions need a connection, so challenges,
scores and confirmations are only accepted online and always re-checked by
the server. A separate local database is not used (ADR-003 in
[DECISIONS.md](DECISIONS.md)).

## Internationalisation

ARB files in `lib/l10n/` (`app_en.arb` is the template; `app_sw.arb`,
`app_lg.arb`) generate `AppLocalizations` via `flutter gen-l10n`
(configured in `l10n.yaml`, run automatically by `flutter pub get`).
Translated today: navigation, offline banner, sign-out and the language
picker. Flutter has no Material strings for Luganda, so fallback delegates
use English for built-in widgets.

## Design system

`lib/app/theme/app_tokens.dart` defines brand colours (Makerere green
`#0B5D3B`, accent lime), a 4-point spacing scale and corner radii.
`app_theme.dart` builds light and dark themes from a seed colour with 48 px
minimum touch targets and the bundled Inter font. Shared widgets keep
statuses (`StatusChip`), dates (`friendlyDay`, `friendlyAgo`) and empty
states consistent. Layouts are tested at 200 % text size.

## Backend

- **`functions/index.js`** — every exported function; see
  [CLOUD_FUNCTIONS.md](CLOUD_FUNCTIONS.md).
- **Pure modules** (`functions/*.js`) — rules and planning logic, mirrored
  in Dart where the app gives instant feedback (for example
  `challenge_rules.dart` ↔ `challenge_eligibility.js`).
- **`firestore.rules` / `storage.rules`** — the client permission boundary;
  see [SECURITY.md](SECURITY.md).
- **`firebase.json`** — functions source, rules files and emulator ports
  (Auth 9099, Firestore 8080, Functions 5001, Storage 9199, UI 4000).

## Quality gates

Formatting, `flutter analyze`, Flutter tests, Functions unit tests and
security-rules tests run locally and in CI; emulator smoke scripts check the
end-to-end flows. See [TESTING.md](TESTING.md).
