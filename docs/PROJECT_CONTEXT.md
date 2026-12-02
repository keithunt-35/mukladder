# MUKLadder Project Context

## Purpose

MUKLadder automates the Makerere University Tennis Ladder Tournament, which
currently depends on manual communication, spreadsheets and administrator
follow-up. The app should provide a reliable source of truth for players,
challenges, results, rankings and administrative decisions.

## Stakeholders and roles

- **Player:** views the ladder, places and responds to challenges, submits
  results and monitors activity.
- **Ladder Admin:** manages registrations, exceptions, challenges, results and
  official ladder operations.
- **Treasurer:** manages and verifies payment-status information.

Roles must be assigned by an authorized backend process. A client must not be
able to grant itself a privileged role.

## Scope

Essential scope includes authentication and role management, player profiles,
live rankings, Normal and G.O.D. challenges, response and result workflows,
walkovers, ranking updates, cooldowns, inactivity penalties, notifications,
admin/Treasurer views, payment-status flags, offline reading and audit history.

Court booking, payment gateways, SMS fallback and multi-sport support are
stretch goals and must wait until essential workflows are stable.

## Target and team

- Course: BSE 3106 — Mobile Networks and Computing
- Academic year: 2026/2027
- Primary platform: Android
- Team: Tugume Keith Kaganda, Niwamanya Joel, Moola Joseph

## Current state (2 December 2026)

**Built and tested** (details in [PROGRESS.md](PROGRESS.md)):

- Accounts: sign-up with optional photo, email verification, sign-in with
  role check, password reset, account deletion, language choice, first-launch
  tour.
- Membership: join request, external MTN MoMo payment reference (a claim),
  Admin verification and placement at a chosen position.
- Ladder: live standings with movement, search, sharing, player profiles
  with ranking charts and head-to-head records.
- Challenges and results: server-enforced placement (four places, 6 a.m.–8
  p.m., one to three days ahead, two-day winner cooldown), match-day score
  submission before 8 p.m., opponent confirmation, trusted ranking updates
  with history and audit, calendar export.
- Admin: dashboard tiles, membership queue, dispute decisions (uphold,
  correct, void), announcements, invite QR code, manual points, CSV exports.
  Treasurer: payment-status overview and export.
- Notifications: in-app and push, scheduled match reminders.
- Security: Firestore and Storage rules with tests, App Check in the app
  (server enforcement switchable), no client ranking writes.

**Not yet done:** testing on a physical phone, deployment to
`mukladder-4351c`, Google Play release steps (app ID, upload key, App
Check registration, privacy policy), native-speaker review of translations.

**Open rule questions** (the official *MUK Ladder Rules, 2025* document is
not in the repository and its 2026 applicability is unconfirmed): missing
scores and walkovers (Rules 7–9), G.O.D. consequences, Rule 10 wording,
dispute outcomes, departing players' positions, reminder times. See
[RULES_TRACEABILITY.md](RULES_TRACEABILITY.md) and
[NEXT_STEPS.md](NEXT_STEPS.md).

The Admin and Treasurer roles are assigned by the project owner; the app
has no shared Admin key.

## Working technology direction

- Flutter/Dart, Android first
- Firebase Auth, Cloud Firestore, Cloud Functions and FCM
- Firestore offline persistence initially
- Pure Dart rule engine for independently testable business rules
- Riverpod for state, go_router for navigation, Firestore's cache for
  offline use (no separate local database); see [DECISIONS.md](DECISIONS.md)
- Free and open-source tools preferred wherever Firebase is not required
