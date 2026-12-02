# Flutter source (`lib/`)

| Path | Contents |
|---|---|
| `main.dart` | start-up: font licence, Firebase, emulators (debug), App Check, messaging |
| `emulator_config.dart` | when and where debug builds use the local emulators |
| `firebase_options.dart` | generated Firebase configuration (public identifiers) |
| `app/` | app widget and router, bottom-navigation shell, brand, theme, shared widgets, platform adapters, language choice |
| `features/` | one folder per feature (below) |
| `l10n/` | `app_en.arb` (template), `app_sw.arb`, `app_lg.arb`; `generated/` is produced by `flutter gen-l10n` |

## Features

Each feature follows the same layers:

```text
domain/        pure models and rules (no Flutter widgets, no Firebase)
data/          repositories (Firestore / Functions, plus in-memory fakes)
application/   Riverpod providers
presentation/  screens and widgets
```

| Feature | Purpose |
|---|---|
| `admin` | Admin dashboard, membership queue, points, announcements, Treasurer screen |
| `audit` | audit-event reads for Admins |
| `auth` | sign-in/up, password reset, email verification, account deletion |
| `challenges` | placing and answering challenges, score entry, calendar export |
| `disputes` | Admin dispute queue and decisions |
| `exports` | CSV exports |
| `invites` | join QR code and `/join` |
| `ladder` | standings, search, sharing |
| `membership` | join request and payment reference |
| `notifications` | alerts list, push setup, device tokens |
| `onboarding` | first-launch tour |
| `players` | own and other players' profiles, photos, ranking chart |
| `results` | scores, confirmation, match history, player record |

More detail: [docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md).
