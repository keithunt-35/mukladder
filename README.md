# MUKLadder

**The Makerere University Tennis Ladder, in your pocket.**

MUKLadder is an Android-first Flutter app that runs the Makerere University
Tennis Ladder Tournament: live standings, challenges, score reporting,
automatic ranking updates, reminders, membership payments, dispute handling
and an audit trail. Every rule-sensitive action (placing a challenge,
recording a result, moving a player up or down) is checked and carried out
by trusted Firebase Cloud Functions, never by the phone alone.

*BSE 3106 – Mobile Networks and Computing · Capstone project · Academic year
2026/2027*

> **Just want to use the app?** Read **[Start Here](docs/START_HERE.md)**, a
> step-by-step guide for new players (no technical knowledge needed). The
> rest of this page is for developers.

[![CI](https://github.com/keithunt-35/mukladder/actions/workflows/ci.yml/badge.svg)](https://github.com/keithunt-35/mukladder/actions/workflows/ci.yml)
· MIT licence · Flutter 3.47.7 · Firebase (`mukladder-4351c`)

---

## Contents

1. [Why MUKLadder](#why-mukladder)
2. [What it does](#what-it-does)
3. [How it works](#how-it-works)
4. [Technology](#technology)
5. [Repository layout](#repository-layout)
6. [Getting started](#getting-started)
7. [Running the app against local Firebase emulators](#running-the-app-against-local-firebase-emulators)
8. [Testing](#testing)
9. [Continuous integration](#continuous-integration)
10. [Deploying](#deploying)
11. [Configuration and secrets](#configuration-and-secrets)
12. [Security model in one page](#security-model-in-one-page)
13. [Project status and known limitations](#project-status-and-known-limitations)
14. [Documentation map](#documentation-map)
15. [Contributing](#contributing)
16. [Team and licence](#team-and-licence)

---

## Why MUKLadder

The ladder is governed by the twelve *MUK Ladder Rules, 2025*, administered
by a Ladder Admin and a Treasurer. Running it by hand (WhatsApp messages,
spreadsheets, chasing scores and payments) is slow, error-prone and hard to
audit. MUKLadder makes the ladder the single source of truth:

- players see the live ladder and can only challenge who the rules allow;
- deadlines (placement window, match-day score deadline, winner cooldown) are
  enforced with server time in the **Africa/Kampala** time zone;
- every ranking change is calculated by one server-side engine and recorded
  with its reason;
- the Admin and Treasurer get queues, exports and alerts instead of manual
  follow-up.

The app never invents a rule. Where the official rules are silent or
unclear, the behaviour is recorded as an open question in
[docs/RULES_TRACEABILITY.md](docs/RULES_TRACEABILITY.md) and left to the
Ladder Admin.

## What it does

### For players

| Area | What you can do |
|---|---|
| **Account** | Sign up with email and password, verify your email, add a profile photo, reset a forgotten password, choose English / Kiswahili / Luganda, delete your account. |
| **Joining** | Request to join, pay the UGX 40,000 annual fee as the Admin instructs, submit the MTN MoMo reference, and get placed on the ladder once the Admin verifies it. |
| **Ladder** | Live standings with medals, weekly movement arrows and activity; search by name; share the top 10 to WhatsApp; tap anyone to see their profile, ranking chart and your head-to-head record. |
| **Challenges** | Challenge up to four places above you (Normal) or by mutual agreement (G.O.D.); pick a match day 1–3 days ahead; accept, decline or propose another date; add the match to your phone calendar. |
| **Results** | Enter the score set by set on match day before 8 p.m.; the opponent confirms or disputes it; the ladder updates for everyone the moment it is confirmed. |
| **Profile** | Your record (played, won, lost, streak, win rate), head-to-head table, ranking-history chart and full match history. |
| **Notifications** | In-app alerts plus push notifications: new challenges, scores to confirm, reminders the day before, on the morning of match day and when the score is still missing. |
| **Comfort** | Light and dark themes, the bundled Inter font, large-text support, an offline banner, and a first-launch tour (*How the ladder works*). |

### For the Ladder Admin

- **Dashboard tiles:** active players, payments to verify, results to review,
  pending challenges, matches this week, audit events.
- **Membership queue:** see join requests and reported payment references;
  verify the payment externally and approve the player at a chosen position.
- **Disputes:** every disputed score arrives as an alert; decide to
  **uphold**, **correct** or **void** it with a written reason shared with
  both players.
- **Announcements:** send a notice (e.g. court closures) to every approved
  member as an in-app and push notification.
- **Invite players:** show a QR code at the courts that opens sign-up.
- **Manual points** (tracked separately from ladder positions).
- **Exports:** standings, members and payments, matches and results as CSV
  files for LibreOffice, Google Sheets or Excel.

### For the Treasurer

- Payment-status overview of every ranked player.
- CSV export of the standings with payment status.

A full walkthrough of every screen is in the
[user guide](docs/USER_GUIDE.md).

## How it works

```mermaid
flowchart LR
  subgraph Phone["Android app (Flutter)"]
    UI["Screens<br/>(presentation)"] --> APP["Riverpod providers<br/>(application)"]
    APP --> DOM["Pure Dart rules<br/>(domain)"]
    APP --> REPO["Repositories<br/>(data)"]
  end
  REPO -- "reads, own-profile writes" --> FS[(Cloud Firestore)]
  REPO -- "callable functions" --> CF["Cloud Functions<br/>(Node 22)"]
  REPO -- "profile photos" --> ST[(Cloud Storage)]
  REPO -- "sign-in" --> AUTH[Firebase Auth]
  CF -- "trusted transactions" --> FS
  CF -- "push" --> FCM[Firebase Cloud Messaging]
  FCM --> Phone
  SCHED["Cloud Scheduler<br/>(Africa/Kampala)"] --> CF
```

A typical match, end to end:

```mermaid
sequenceDiagram
  participant A as Challenger
  participant CF as Cloud Functions
  participant FS as Firestore
  participant B as Opponent
  A->>CF: createChallenge(opponent, type, match day)
  CF->>FS: checks range, 6 a.m.–8 p.m. window, 1–3 days ahead, cooldown
  CF-->>B: notification "New challenge"
  B->>FS: accept (allowed by security rules)
  Note over A,B: Match day — reminders at 07:00 and 17:00
  A->>CF: submitMatchResult("6-4, 6-3")
  CF->>FS: checks participant, match day, before 8 p.m.
  CF-->>B: notification "Confirm match result"
  B->>CF: confirmMatchResult
  CF->>FS: one transaction: rankings, history, cooldown, audit
  CF-->>A: "Result confirmed — ladder updated"
```

Key ideas:

- **The server is authoritative.** Clients cannot create challenges or
  results, or write rankings at all; the Firestore security rules deny it and
  tests prove it. Players may only make the narrow writes the rules allow
  (accept/decline a challenge, dispute a score, edit their own profile).
- **One ranking engine.** Player confirmations and Admin dispute decisions go
  through the same transaction code (`applyMatchOutcome`).
- **Pure, tested rules.** Every rule is a pure function with unit tests, both
  in Dart (`lib/features/*/domain`) and in JavaScript (`functions/*.js`).
- **Auditable.** Ranking changes append to `players/{id}/rankingHistory`;
  privileged actions append to `auditEvents`.

Details: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) and
[docs/CLOUD_FUNCTIONS.md](docs/CLOUD_FUNCTIONS.md).

## Technology

All tools are free; open-source alternatives are preferred wherever Firebase
is not required (see ADR-012 in [docs/DECISIONS.md](docs/DECISIONS.md)).

| Layer | Choice |
|---|---|
| App | Flutter 3.47.7 / Dart 3.13, Material 3, Android first |
| State and navigation | Riverpod 3, go_router 18 |
| Backend | Firebase Auth, Cloud Firestore, Cloud Functions v2 (Node 22), Cloud Storage, Cloud Messaging, App Check, Cloud Scheduler |
| Charts, sharing, calendar | fl_chart (MIT), share_plus (BSD), add_2_calendar (MIT) |
| Other packages | connectivity_plus, qr_flutter, image_picker, shared_preferences, intl / flutter_localizations |
| Font | Inter 4.1 (SIL Open Font Licence) |
| Tests | flutter_test, Node's built-in `node:test`, `@firebase/rules-unit-testing`, Firebase Emulator Suite |
| CI | GitHub Actions |

## Repository layout

```text
mukladder/
├── lib/                       Flutter app
│   ├── main.dart              Firebase, emulators, App Check, licences
│   ├── app/                   App widget, router, shell, theme, shared UI
│   │   ├── localization/      Language choice and Luganda fallbacks
│   │   ├── platform/          Share sheet, calendar, connectivity
│   │   ├── presentation/      Status chips, date labels, empty states…
│   │   └── theme/             Design tokens, light and dark themes
│   ├── features/<feature>/    One folder per feature:
│   │   ├── domain/            pure models and rules (no Flutter/Firebase)
│   │   ├── data/              Firestore / Functions repositories
│   │   ├── application/       Riverpod providers
│   │   └── presentation/      screens and widgets
│   └── l10n/                  ARB translations (en, sw, lg) + generated code
├── functions/                 Cloud Functions (index.js) + pure rule modules
├── tests/rules/               Firestore and Storage security-rules tests
├── test/                      Flutter unit and widget tests
├── scripts/                   Emulator seeding and end-to-end checks
├── docs/                      Design, decisions, guides (see below)
├── assets/                    Brand mark, Inter font and its licence
├── firestore.rules            Firestore security rules
├── storage.rules              Storage security rules
├── firebase.json              Firebase and emulator configuration
└── .github/workflows/ci.yml   Continuous integration
```

Features in `lib/features/`: `admin`, `audit`, `auth`, `challenges`,
`disputes`, `exports`, `invites`, `ladder`, `membership`, `notifications`,
`onboarding`, `players`, `results`. Each is described in
[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md#feature-guide).

## Getting started

### Prerequisites

| Tool | Version | Needed for |
|---|---|---|
| Flutter SDK | 3.47.7 (CI is pinned to it) | the app |
| Android Studio + Android SDK | recent | building and running on Android |
| Node.js | 22 | Cloud Functions and their tests |
| Java | 21 or newer | Firebase emulators |
| Firebase CLI | 15+ (`npm install -g firebase-tools`) | emulators and deployment |
| Git | any | source control |

```bash
flutter doctor
```

### Install

```bash
git clone https://github.com/keithunt-35/mukladder.git
cd mukladder
flutter pub get
(cd functions && npm ci)
(cd tests/rules && npm ci)
```

### Run the app

Debug builds on a phone or emulator talk to the **local Firebase
emulators** by default (see `lib/emulator_config.dart`); the next section
shows how to start them. To use the real Firebase project instead:

```bash
flutter run --dart-define=USE_FIREBASE_EMULATOR=false
```

Release builds always use the real project.

## Running the app against local Firebase emulators

The emulators give you a private copy of Auth, Firestore, Functions and
Storage, with demo accounts, so nothing touches real data.

**One step (Windows, macOS, Linux):** create an Android virtual device in
Android Studio once (Device Manager), then from the repository root run

```bash
node scripts/simulate.js                 # demo accounts
node scripts/simulate.js --seed=season   # 2026 season snapshot instead
```

It starts the Firebase emulators, seeds them, boots the Android emulator (or
reuses a running one) and runs the app on it. Press `q` to quit; the
Firebase emulators stop with it. `--help` lists the options.

The same thing by hand:

```bash
# 1. Start the emulators (UI at http://127.0.0.1:4000)
firebase emulators:start --project mukladder-4351c

# 2. In another terminal, create the demo accounts and ladder
node scripts/create-test-users.js

# 3. Run the app (Android emulator reaches the Mac at 10.0.2.2 automatically)
flutter run
```

Demo accounts (emulator only):

| Email | Password | Role |
|---|---|---|
| `admin@mukladder.test` | `admin123` | Ladder Admin |
| `treasurer@mukladder.test` | `treasurer123` | Treasurer |
| `player1@mukladder.test` … `player4@mukladder.test` | `player123` | Ranked players |
| `pending@mukladder.test` | `player123` | Player waiting for approval |

On a **physical phone**, put the phone and the computer on the same Wi-Fi,
temporarily add `"host": "0.0.0.0"` to each emulator in `firebase.json`, and
run with the computer's address:

```bash
flutter run --dart-define=FIREBASE_EMULATOR_HOST=192.168.1.20
```

A full classroom demo script is in
[docs/DEMO_RUNBOOK.md](docs/DEMO_RUNBOOK.md).

## Testing

| Suite | Command | What it covers |
|---|---|---|
| Format + analysis | `dart format --output=none --set-exit-if-changed lib test` and `flutter analyze` | style and static errors |
| Flutter tests | `flutter test` | domain rules, labels, CSV, stats, translations and widget flows (about 110 tests) |
| Functions unit tests | `cd functions && npm test` | every pure server rule module (about 55 tests) |
| Security rules | `cd tests/rules && npm test` | who may read and write each collection (about 40 tests; starts its own emulators) |
| End-to-end, matches | `node scripts/smoke-test-emulator.js` (emulators + seed running) | challenge → result → confirm → ranking, reminders, announcements, deletion, email verification |
| End-to-end, disputes | `node scripts/smoke-test-disputes.js` | uphold / correct / void and player confirmation |

`smoke-test-emulator.js` places real challenges, so it only passes between
**6 a.m. and 8 p.m. Kampala time**. The disputes script works any time.
Both can be run in one go:

```bash
firebase emulators:exec --project mukladder-4351c --only auth,firestore,functions \
  "node scripts/create-test-users.js && node scripts/smoke-test-disputes.js"
```

More in [docs/TESTING.md](docs/TESTING.md).

## Continuous integration

Every push and pull request to `main` runs
[`.github/workflows/ci.yml`](.github/workflows/ci.yml):

1. **Flutter analyze and test** — formatting check, `flutter analyze`,
   `flutter test` (Flutter pinned to 3.47.7).
2. **Cloud Functions unit tests** — `npm ci && npm test` on Node 22.
3. **Firestore and Storage rules tests** — runs `tests/rules` inside the
   emulators with Java 21.

## Deploying

Deployment is an owner action that needs the Firebase login for
`mukladder-4351c` and the Blaze plan (Cloud Functions and Cloud Scheduler).

```bash
firebase deploy --only functions,firestore:rules,storage
```

Always deploy **functions and rules together**: the rules deny the direct
writes the old app used, so one without the other breaks the app.

Releasing to Google Play (permanent app ID, upload key, App Check,
privacy policy, Data safety form) is a separate checklist in
[docs/RELEASE.md](docs/RELEASE.md).

## Configuration and secrets

| Item | Where | In Git? |
|---|---|---|
| Firebase app config | `android/app/google-services.json`, `lib/firebase_options.dart` | Yes (public identifiers; access is controlled by rules and App Check) |
| Emulator switch | `--dart-define=USE_FIREBASE_EMULATOR`, `FIREBASE_EMULATOR_HOST` | — |
| Functions settings | `functions/.env` (template: `functions/.env.example`), e.g. `ENFORCE_APP_CHECK=true` | **No** |
| Android upload key | `android/key.properties` + `.jks` file (template: `android/key.properties.example`) | **Never** |
| Service-account keys | none needed | **Never** |

## Security model in one page

- **Authentication:** Firebase Auth (email and password), email
  verification required to join the ladder, password reset by email.
- **Authorisation:** roles (`player`, `admin`, `treasurer`) live in
  `users/{uid}.role`, are assigned only by the project owner or trusted
  functions, and are re-checked on the server for every privileged call.
- **Firestore rules:** no client may create challenges or results, write
  rankings, ranking history, notifications, points, announcements or audit
  events; players see only their own matches' results; pending players
  cannot see the member list.
- **App Check:** the app attests itself (Play Integrity); server enforcement
  is switched on with `ENFORCE_APP_CHECK=true` after registration.
- **Privacy:** no payment credentials are stored; account deletion removes
  personal data and keeps only anonymous match records.

Full details: [docs/SECURITY.md](docs/SECURITY.md).

## Project status and known limitations

The app is feature-complete for the demo. It has not yet been tried on a
physical phone or deployed to the real Firebase project. Open items:

- **Waiting on the Ladder Admin** — the official *MUK Ladder Rules, 2025*
  document; what happens when no score arrives by 8 p.m. (walkovers, Rules
  7–9); G.O.D. consequences; Rule 10 inactivity wording; how disputes should
  be decided; what happens to a departing player's position; reminder
  times.
- **Owner actions** — deploy functions and rules; choose the permanent app
  ID; create the release key; register App Check; write a privacy policy.
- **Translations** — Kiswahili and Luganda cover the main menus and are
  drafts awaiting native-speaker review.
- **Join QR code** — opens the app only where it is already installed.

The live list is [docs/NEXT_STEPS.md](docs/NEXT_STEPS.md); the history of
what was built is [docs/PROGRESS.md](docs/PROGRESS.md).

## Documentation map

| Document | Read it to… |
|---|---|
| [docs/START_HERE.md](docs/START_HERE.md) | start using the app as a new player, step by step |
| [docs/README.md](docs/README.md) | find any document quickly |
| [docs/USER_GUIDE.md](docs/USER_GUIDE.md) | learn every screen as a player, Admin or Treasurer |
| [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md) | understand the problem, roles and scope |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | understand the code structure and data flow |
| [docs/CLOUD_FUNCTIONS.md](docs/CLOUD_FUNCTIONS.md) | look up any server function: inputs, checks, effects |
| [docs/DATA_MODEL.md](docs/DATA_MODEL.md) | see every Firestore collection and field |
| [docs/SECURITY.md](docs/SECURITY.md) | see who can do what, and why |
| [docs/RULES_TRACEABILITY.md](docs/RULES_TRACEABILITY.md) | trace each ladder rule to code and tests |
| [docs/SETUP.md](docs/SETUP.md) | set up a development machine and Firebase |
| [docs/TESTING.md](docs/TESTING.md) | run and extend the tests |
| [docs/DEMO_RUNBOOK.md](docs/DEMO_RUNBOOK.md) | run a classroom demo |
| [docs/RELEASE.md](docs/RELEASE.md) | ship to Google Play |
| [docs/DECISIONS.md](docs/DECISIONS.md) | read why each technical choice was made (ADRs) |
| [docs/PROGRESS.md](docs/PROGRESS.md) / [docs/NEXT_STEPS.md](docs/NEXT_STEPS.md) | see what is done and what is left |
| [docs/PITFALLS.md](docs/PITFALLS.md) | avoid known traps |
| [CONTRIBUTING.md](CONTRIBUTING.md) | contribute changes |

## Contributing

Read [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md). In
short: small, tested changes; run format, analysis and tests; keep rules in
pure functions; record new dependencies as ADRs; never commit secrets;
update `docs/PROGRESS.md` and `docs/NEXT_STEPS.md`.

## Team and licence

- Tugume Keith Kaganda
- Niwamanya Joel
- Moola Joseph

Lecturer: Drake Patrick Mirembe, PhD. Ladder Admin: Mr. Kibirige Dean.

Released under the [MIT Licence](LICENSE). The bundled Inter font is under
the SIL Open Font Licence ([assets/fonts/inter/OFL.txt](assets/fonts/inter/OFL.txt)).
