# Architecture Decision Records

Decisions are recorded here before they become hidden assumptions. Statuses:
**proposed**, **approved** and **implemented**.

## ADR-001 — Flutter/Dart Android-first application

- **Date:** 2026-10-23
- **Status:** Implemented (baseline)
- **Problem:** Select the application platform and implementation environment.
- **Options:** Native Android, cross-platform Flutter, web-first application.
- **Decision:** Retain the existing Flutter/Dart project and target Android first.
- **Reason:** The repository already contains a Flutter application and Android
  scaffolding; this preserves existing work and matches the project scope.
- **Trade-offs:** Some platform-specific integration may still be required.

## ADR-002 — Firebase backend direction

- **Date:** 2026-10-23
- **Status:** Proposed
- **Problem:** Provide authentication, synchronized data, trusted automation and
  notifications.
- **Options:** Firebase, a custom hosted API, local-only storage.
- **Decision:** Use Firebase Auth, Firestore, Cloud Functions and FCM.
- **Reason:** This matches the approved project direction and supplies backend
  authorization, transactions, scheduled jobs and mobile notifications.
- **Trade-offs:** Requires project configuration, security rules, emulator
  testing and external Firebase setup. No production credentials are present.

## ADR-003 — Firestore offline persistence first

- **Date:** 2026-10-23
- **Status:** Proposed
- **Problem:** Support offline viewing without compromising official state.
- **Options:** Firestore cache, Hive, SQLite.
- **Decision:** Begin with Firestore-supported offline persistence and add a
  local database only if measured requirements justify it.
- **Reason:** It minimizes dependencies while supporting synchronized reads.
- **Trade-offs:** Cache behavior and pending writes must be tested carefully.

## ADR-004 — State management package

- **Date:** 2026-10-23
- **Status:** Implemented
- **Problem:** Choose a maintainable state-management approach.
- **Options:** Riverpod, Bloc, Provider.
- **Decision:** Use Riverpod through `flutter_riverpod`.
- **Reason:** It provides testable dependency injection and application state
  without requiring generated code for the initial MVP.
- **Trade-offs:** The team must learn Riverpod's provider lifecycle and avoid
  putting business logic directly in widgets.

## ADR-005 — Navigation package

- **Date:** 2026-10-23
- **Status:** Implemented
- **Problem:** Provide simple, testable navigation for the MVP.
- **Options:** Flutter Navigator APIs, `go_router`, another routing package.
- **Decision:** Use `go_router` with an indexed shell for the main destinations.
- **Reason:** It provides declarative routes and a straightforward path to
  role-aware routing when real authentication is added.
- **Trade-offs:** Route configuration is an additional abstraction for the
  small initial app.

## ADR-006 — Firebase Storage for profile photos

- **Date:** 2026-11-04
- **Status:** Implemented in app; Firebase bucket/rules setup pending
- **Problem:** Let players upload a profile image that can be shown on their
  profile and next to their name in the ladder.
- **Options:** Store image files in Firestore, use a third-party image host, or
  use the project's Firebase Storage bucket.
- **Decision:** Use Firebase Storage with one JPEG at
  `profilePhotos/{uid}/profile.jpg`, an upload-size limit of 5 MB, and rules
  limiting writes to the authenticated owner. Store the download URL on the
  Firestore user profile and linked player record.
- **Reason:** The app already uses Firebase Auth and Firestore, and Storage
  provides object storage with Firebase Authentication rules.
- **Trade-offs:** Storage must be enabled and its rules deployed in the Firebase
  project. Existing seeded roster entries need a verified Auth UID link before
  their account photo can appear in the ladder. Firebase plan or billing
  requirements must be checked by the project owner.

## ADR-007 — Admin-verified registration and initial position

- **Date:** 2026-11-05
- **Status:** Implemented as a Callable Function; Emulator Suite validation
  and deployment pending
- **Problem:** New accounts must not join the active ladder until the
  UGX 40,000 fee is received and an authorized Admin accepts them.
- **Decision:** Keep player signups pending. A Firebase Callable Function
  verifies the caller's Admin role, records the Admin's manual payment
  confirmation and selected initial position in one audited Firestore
  transaction. The transaction shifts later positions and rejects gaps or
  duplicate positions. Client Firestore rules continue to deny ranking writes.
- **Reason:** The paper describes payment as a status flag, excludes a payment
  gateway from the MVP, and the user confirmed that initial positions are
  assigned manually by the Admin.
- **Trade-offs:** Admin approval is only available after the function and
  Firestore Rules are Emulator-tested and deployed. This workflow does not
  implement ranking changes from match results or validate payment evidence.

## ADR-008 — Server-timestamped app activity

- **Date:** 2026-11-05
- **Status:** Implemented in app; rules deployment pending
- **Problem:** Ladder activity timestamps must represent actual app use rather
  than seeded or hardcoded dates.
- **Decision:** Write `lastActivityAt` with Firestore server timestamps on
  sign-in, app resume and every five minutes while foregrounded; render missing
  values as no recorded activity.
- **Reason:** Server time avoids relying on user-device clocks, and the
  heartbeat keeps active sessions current.
- **Trade-offs:** Each signed-in foreground session writes at a five-minute
  interval; actual updates require the revised rules to be deployed.

## ADR-009 — Explicit role selection and audited manual player points

- **Date:** 2026-11-05
- **Status:** Implemented in app and Functions; deployment pending
- **Problem:** Let users choose the intended sign-in role and let Admins
  inspect player point totals and award points without inventing match-scoring
  or ranking rules.
- **Decision:** Show Player, Admin and Treasurer sign-in modes, then compare
  the selection with the role loaded from the trusted user profile. A mismatch
  signs out and is rejected; selecting Admin never grants that role. Admins
  can add positive whole-number points with a required reason. The backend
  records each adjustment transactionally in a total, immutable event and
  audit record. Point totals do not automatically change ladder positions.
- **Reason:** The existing project has no approved point-scoring formula and
  explicitly protects ranking changes from client writes.
- **Trade-offs:** Deploy `addPlayerPoints` and the updated Firestore Rules
  before using these dashboard features. Awarding points from match results
  requires separate confirmation of official scoring rules.

## ADR-010 — MTN MoMo external payment report and Admin verification

- **Date:** 2026-11-06
- **Status:** Implemented as a pending-membership workflow; deployment and
  merchant integration pending
- **Problem:** Let a new player request to join, notify Admins, and report a
  UGX 40,000 subscription payment without claiming an unverified payment is
  confirmed.
- **Decision:** Signup creates a non-member account with no join request.
  `requestToJoinLadder` sends persistent in-app notifications to Admins.
  Because no MTN MoMo merchant account is configured, the app does not take a
  payment; the player must obtain official payment instructions externally
  and submit a transaction reference. `reportLadderPayment` notifies Admins,
  but marks payment only as reported. An Admin must verify the transaction
  externally, confirm that verification, assign a position, and approve via
  the existing trusted transaction. Only then is membership activated.
- **Reason:** The payment provider was selected as MTN MoMo, but the user
  confirmed the merchant account is not ready. A reference submitted by a
  player is not proof of settlement.
- **Trade-offs:** Alerts are persisted and live in the Admin dashboard; FCM
  push delivery and actual MTN MoMo collection/callback verification are not
  part of this phase. Deploy the new callable functions and Firestore Rules
  before using the workflow.

## ADR-011 — Design tokens, light/dark theme and human-readable statuses

- **Date:** 2026-12-01
- **Status:** Implemented (first UI refinement step)
- **Problem:** Colours, spacing and radii were hard-coded across
  `lib/app/app.dart`, there was no dark theme, and screens showed raw enum
  names such as `alternativeDateProposed` and numeric dates like `5/11/2026`.
- **Decision:** Add `lib/app/theme/app_tokens.dart` (brand colours, a
  4/8/12/16/24/32 spacing scale, chip/control/card/hero radii) and
  `lib/app/theme/app_theme.dart` (light and dark Material 3 themes from one
  green seed, 48 px minimum button height). Add pure-Dart label helpers in
  `lib/app/presentation/` that describe challenge, result and payment status
  from the viewer's perspective, a `StatusChip` that always shows text, and
  friendly date helpers ("Today", "Tomorrow", "Thu 5 Nov", "4:05 pm").
- **Reason:** Consistency and readable status are the cheapest, lowest-risk
  improvements to perceived quality and usability.
- **Trade-offs:** No new dependency was added; the app still uses the
  platform font. A custom typeface (for example Inter via bundled font assets)
  needs a separate decision. Remaining screens still use some literal spacing
  values and should migrate to the tokens as they are extracted from
  `app.dart`.

## ADR-012 — Prefer free and open-source tooling; keep Firebase for now

- **Date:** 2026-12-01
- **Status:** Accepted
- **Problem:** The project owner prefers free and open-source software, but
  the backend is built on Firebase, which is proprietary.
- **Decision:** Keep Firebase (Auth, Firestore, Cloud Functions, Storage,
  FCM) until the deployment, smoke test and remaining rule work are done.
  For every new tool, library, font, CI action or service, evaluate a free
  and open-source option first and record the choice here. Supabase,
  PocketBase and Appwrite remain candidates if a backend migration is
  revisited.
- **Reason:** A backend migration would require rewriting every repository,
  the security rules and all Cloud Functions, delaying a working release.
- **Trade-offs:** Vendor lock-in to Firebase remains for now. The repository,
  domain logic and ranking engine are kept framework-independent to make a
  later migration feasible.

## ADR-013 — Security-rules tests with @firebase/rules-unit-testing

- **Date:** 2026-12-01
- **Status:** Accepted
- **Problem:** `firestore.rules` and `storage.rules` guard every
  rule-sensitive write but had no automated tests, so a rules edit could
  silently reopen direct client writes to challenges, results or rankings.
- **Decision:** Add an isolated test package in `tests/rules/` using
  `@firebase/rules-unit-testing` 5.x and its peer `firebase` 12.x (both Apache-2.0,
  maintained by Google) with Node's built-in `node:test` runner. Run it with
  `firebase emulators:exec`, which starts and stops the emulators for the
  run. (firebase 13 requires Node 24; the project and Functions use Node 22.)
  Keep it out of `functions/` so these dev-only packages are never part
  of a Cloud Functions deployment.
- **Reason:** Open-source, the official way to test Firebase rules, and no
  extra test framework is needed.
- **Trade-offs:** Running the tests needs Java and the Firestore and Storage
  emulator downloads (free but not open source); CI downloads them on each
  run.

## ADR-014 — Device integrations: share_plus and add_2_calendar

- **Date:** 2026-12-01
- **Status:** Accepted
- **Problem:** Players asked to share the standings (mostly to WhatsApp) and
  to put accepted matches in their phone calendar.
- **Decision:** Add `share_plus` (BSD-3-Clause, Flutter Community) for the
  system share sheet and `add_2_calendar` (MIT) to open the phone's calendar
  app with the match filled in. Both sit behind `DeviceActions`
  (`lib/app/platform/device_actions.dart`) so widget tests replace them.
  The calendar event is all-day on the match date because the app records
  a match day, not a start time. No calendar permission is requested: the
  user confirms the event in their own calendar app. Android declares the
  `INSERT` calendar intent in `<queries>`; iOS has calendar usage strings.
- **Reason:** Free and open-source, widely used, no backend changes, no
  personal data leaves the phone except what the user chooses to share.
- **Trade-offs:** Two more plugins to keep updated.

## ADR-015 — Player record and ranking history chart (fl_chart)

- **Date:** 2026-12-01
- **Status:** Accepted
- **Problem:** Players could see a list of their matches but not their
  record, their results against each opponent, or how their position has
  changed over time. The server kept only the latest position.
- **Decision:** Compute played / won / lost / streak and head-to-head in pure
  Dart (`PlayerStats`) from confirmed results only, using the server's
  `winnerId` (or, for older results, the challenger-first score). Add a
  server-only `players/{id}/rankingHistory` subcollection written in the same
  transaction as every ranking change, and draw it with `fl_chart` (MIT) as
  a step line with #1 at the top.
- **Reason:** Reuses existing data; the history is append-only and written
  only by trusted code, so it stays auditable. fl_chart is free, open source
  and widely used.
- **Trade-offs:** History starts from this change; earlier moves are not
  back-filled. One extra document write per changed position.

## ADR-016 — Scheduled match reminders and Admin announcements

- **Date:** 2026-12-01
- **Status:** Accepted (reminder times provisional until the Ladder Admin
  confirms them)
- **Problem:** Players miss match days and the 8 p.m. result deadline, and
  the Admin has no way to notify every member at once.
- **Decision:** One scheduled Cloud Function, `sendMatchReminders`
  (`0 7,17,18 * * *`, Africa/Kampala, so the project stays within Cloud
  Scheduler's three free jobs), plans reminders in pure JS (`functions/reminder_plan.js`) and write normal
  `notifications` documents, which the existing push trigger delivers:
  18:00 "Match tomorrow", 07:00 "Match day", and 17:00 "Submit your score"
  for matches still without a result. Notification ids are deterministic,
  so a retried job never sends twice. A `sendAnnouncement` callable lets
  only the Admin (role checked on the server) send a title (≤80) and
  message (≤500) to every approved, active member; it records an
  `announcements` document and an audit event.
- **Reason:** Uses only Firebase features already in the project; no new
  dependency. Reminder times are conveniences, not ladder rules; the 8 p.m.
  deadline itself is unchanged.
- **Trade-offs:** Cloud Scheduler (Blaze plan) is needed once deployed. Reminder times are fixed in code until the Admin confirms them.

## ADR-017 — Spreadsheet (CSV) exports without a new dependency

- **Date:** 2026-12-01
- **Status:** Accepted
- **Problem:** The Admin and Treasurer need records outside the app (for the
  report, meetings and bookkeeping).
- **Decision:** Build CSV files in pure Dart (`features/exports/domain`):
  RFC 4180 quoting, CRLF line endings, UTF-8 with BOM, and an apostrophe
  before cells starting with `= + - @` so spreadsheets never run them as
  formulas. Share them through the existing `share_plus` share sheet. The
  Admin can export standings, members and payments, and matches and
  results; the Treasurer can export standings with payment status. The
  data comes from reads the security rules already allow for that role.
- **Reason:** CSV is a simple open format that opens in LibreOffice, Google
  Sheets and Excel; a few lines of code avoid another package.
- **Trade-offs:** The members export contains emails and payment
  references; once shared, the file is outside the app's access controls.
  The export menu is shown only on the Admin and Treasurer screens.

## ADR-018 — Bundled Inter typeface and offline banner (connectivity_plus)

- **Date:** 2026-12-01
- **Status:** Accepted
- **Problem:** Text looked different on every Android phone (each maker
  ships its own system font), and players had no sign that they were
  offline while Firestore served cached data.
- **Decision:** Bundle Inter 4.1 (SIL Open Font License 1.1, official
  release from github.com/rsms/inter) as five static weights (400–800,
  about 2 MB) under `assets/fonts/inter/` with its licence, registered on
  Flutter's licences page. Add `connectivity_plus` (BSD-3-Clause) and show
  a small banner above the navigation bar when the phone has no network;
  Firestore's offline cache and write queue are unchanged.
- **Reason:** Consistent, highly legible text with free licensing; offline
  feedback without a new backend feature.
- **Trade-offs:** About 2 MB larger app. Connectivity reports the network,
  not internet reachability, so the banner is a hint only.

## ADR-019 — Join QR code (qr_flutter) and Kiswahili / Luganda menus

- **Date:** 2026-12-01
- **Status:** Accepted (translations are drafts pending native-speaker
  review)
- **Problem:** New players at the courts had to be told how to find the
  sign-up screen, and the app was English-only.
- **Decision:** The Admin workspace shows a QR code (`qr_flutter`,
  BSD-3-Clause) for `mukladder://app/join`, declared as an Android intent
  filter and an iOS URL scheme. The `/join` route opens the create-account
  form (or the ladder if already signed in). It is not an invitation token:
  joining still needs the Admin's payment verification. Translations use
  Flutter's own `gen-l10n` (`flutter_localizations`, `intl`, both
  BSD-3-Clause) with ARB files in `lib/l10n/`. English, Kiswahili and
  Luganda cover the navigation, offline banner, sign-out and the language
  picker; everything else stays English for now. Flutter has no Material
  strings for Luganda, so Material widgets fall back to English there. The
  choice is stored on the phone with `shared_preferences`.
- **Reason:** Free, standard Flutter tooling; translations can be extended
  string by string without new dependencies.
- **Trade-offs:** The QR link only opens the app if it is installed (no web
  page or store listing exists yet). Kiswahili and Luganda wording was
  drafted without a native speaker and must be reviewed before release;
  most screens remain English until more strings are moved into the ARB
  files.

## ADR-020 — Password reset, self-service account deletion, release signing

- **Date:** 2026-12-01
- **Status:** Accepted (handling of a departed player's ladder position
  pending Ladder Admin confirmation)
- **Problem:** Users could not recover a forgotten password; Google Play
  requires in-app account deletion; release builds were signed with the
  debug key.
- **Decision:**
  - *Password reset* uses Firebase Auth's reset email from the sign-in form.
    The app shows the same message whether or not the address has an
    account.
  - *Account deletion* is a `deleteMyAccount` callable. It removes the Auth
    user, `users/{uid}`, push tokens, the user's notifications and profile
    photos, and records an audit event. Unranked players' `players` record
    is deleted. A ranked player's record is replaced by an anonymous
    "Former player" entry and their position is **not changed**: the
    official rules do not say what happens when a player leaves, so the
    Admin is notified to decide. Deletion is refused while the user has
    open challenges, and for the only Admin.
  - *Release signing* reads git-ignored `android/key.properties`; without
    it the release build warns and uses the debug key. Steps are in
    `docs/RELEASE.md`.
- **Reason:** Standard, free Firebase features; keeps ranking changes
  rule-based and server-side; no secrets in the repository.
- **Trade-offs:** A "Former player" can hold a ladder slot until the Admin
  acts. Match records keep the anonymous user id for auditability.

## ADR-021 — Firebase App Check (switchable enforcement) and email verification

- **Date:** 2026-12-01
- **Status:** Accepted; App Check enforcement off until the app is
  registered for App Check
- **Problem:** Anyone with the project's public config could call the
  Cloud Functions from a script, and accounts could be created with
  someone else's email address.
- **Decision:**
  - The app activates App Check with `firebase_app_check` (BSD-3-Clause):
    Play Integrity / DeviceCheck in release builds, the debug provider in
    debug builds. All callable functions use `enforceAppCheck` from
    `ENFORCE_APP_CHECK` in `functions/.env` (git-ignored; template in
    `functions/.env.example`), off by default. Firestore and Storage
    enforcement are console switches, turned on at the same time.
  - New accounts get a verification email. `requestToJoinLadder` refuses
    users whose token is not `email_verified`; the membership card shows
    "Verify your email to join" with *Resend email* and *I've verified*
    (which reloads the user and refreshes the ID token). Existing
    approved players are not affected.
- **Reason:** Free Firebase features; enforcement cannot be switched on
  before registration without locking every user out, so it is a
  deploy-time setting rather than code.
- **Trade-offs:** Play Integrity needs the final app ID and a Play Console
  link. Until enforcement is on, App Check only collects metrics. The
  verification gate applies to the join request only.

## ADR-022 — Player directory, ladder search and first-launch onboarding

- **Date:** 2026-12-01
- **Status:** Accepted
- **Problem:** Players could not look at another member's profile or find
  someone in a long ladder, and new users had no explanation of how the
  ladder works.
- **Decision:** Tapping a ladder row opens `/players/{id}`: photo,
  position, movement this week, last activity, the ranking-history chart
  and the viewer's own head-to-head record against that player (players
  may only read results of their own matches, so a member's full record is
  not shown). The ladder has a name search that keeps real positions and
  the viewer's challenge eligibility. A four-page intro runs once on first
  launch (remembered with `shared_preferences`) and can be reopened from
  Profile → *How the ladder works*. Its wording only restates rules the
  app already enforces; a test checks those phrases.
- **Reason:** No new dependencies or data; respects the existing security
  rules.
- **Trade-offs:** If the official rules change, the intro text must be
  updated with the code. Other players' overall win/loss records would need
  a server-maintained summary if wanted later.

## ADR-023 — Admin dispute workflow

- **Date:** 2026-12-01
- **Status:** Accepted (which outcome fits which dispute pending Ladder
  Admin confirmation)
- **Problem:** A disputed score stayed disputed forever: nothing told the
  Admin, and there was no trusted way to settle it. The rules also let an
  Admin edit a result directly from the app, outside the audited flow.
- **Decision:**
  - `notifyAdminsOfDispute` (Firestore trigger) alerts every Admin when a
    score is disputed.
  - `resolveDisputedResult` (Admin-only callable, written reason required)
    offers three neutral tools: **uphold** the submitted score, **correct**
    it (challenger first, must have a clear winner; the original is kept as
    `originalScore`), or **void** the match (result `voided`, challenge
    `completed` with `resultVoided`, no ranking change). Uphold and correct
    go through `applyMatchOutcome`, the same transaction code as a player's
    confirmation (ranking engine, history, cooldown, notifications, audit).
  - Firestore rules no longer let Admins update results directly.
  - The Admin workspace lists disputes with a *Decide* dialog.
- **Reason:** The official rules do not say how disputes are settled, so
  the app does not choose an outcome; it gives the Admin auditable tools
  and records the reason. One shared code path keeps ranking changes
  consistent.
- **Trade-offs:** A void leaves both players free to challenge again under
  the normal rules; whether a replay is required is the Admin's call.

## ADR-024 — Visual redesign and shared UI kit

- **Date:** 2026-12-25
- **Status:** Implemented
- **Problem:** The lecturer found the interface plain. Screens mixed raw
  `ListTile` cards, ad-hoc spacing and several heading styles; the most
  important information (your rank, what to do next) did not stand out,
  and the tab order put Profile before the daily tasks.
- **Decision:**
  - Tokens (`app_tokens.dart`): 4-point spacing scale with a 20 dp page
    margin, larger radii, two shadow levels and motion durations.
  - Theme (`app_theme.dart`): explicit Inter type scale, tabular figures
    for positions, filled borderless inputs, 52 dp primary buttons,
    pill-shaped navigation indicator, themed sheets, dialogs, snack bars
    and segmented buttons, a tuned dark palette, and the Android
    fade-forward page transition.
  - Shared kit (`lib/app/presentation/ui_kit.dart`): `ScreenTitle`,
    `SectionHeader`, `Callout`, `IconTile`, `GroupedCard`/`GroupedTile`,
    `BrandHero` (green gradient with faint court lines), `HeroChip`,
    `CountPill`, `SkeletonBar`. Status colours come from one
    `toneColors` function.
  - Screens: branded sign-in header with the form on a raised card;
    ladder hero with the rank in lime; standings rows with a left accent
    on your own row; challenge cards with a summary row, direction badge,
    detail panel, deadline callout and a divided action bar; grouped
    Alerts with unread markers; profile hero with the photo editor built
    into the avatar and settings in grouped rows; Admin and Treasurer
    dashboards with key numbers first; a Request → Pay → Approval
    tracker on the membership card.
  - Tabs reordered to Ladder, Challenges, Alerts, Profile (most frequent
    task first, account last), with badges for pending actions and
    unread alerts.
- **Reason:** Consistent hierarchy, spacing and colour roles make the app
  look finished and make the next action obvious (Material 3 guidance,
  Nielsen's heuristics on visibility of status and consistency). One kit
  keeps future screens consistent at no extra cost.
- **Trade-offs:** No new dependencies or assets. Alert icons are chosen
  from words in the alert text, because alerts have no type field. No
  official rule or server behaviour changed; wording of rules is
  unchanged.
