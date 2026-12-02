# Contributing to MUKLadder

Thank you for helping. This guide explains how changes are made. The full
working agreement for the team (and for coding assistants) is in
[AGENTS.md](AGENTS.md) and [docs/MASTER_PROMPT.md](docs/MASTER_PROMPT.md).

## Before you start

1. Set up your machine with [docs/SETUP.md](docs/SETUP.md).
2. Read [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md),
   [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md),
   [docs/PROGRESS.md](docs/PROGRESS.md) and
   [docs/NEXT_STEPS.md](docs/NEXT_STEPS.md).
3. Check the current code and `git status`; the docs may lag behind.

## Ground rules

- **Never invent or reinterpret an official ladder rule.** If the rules are
  unclear, record the question in
  [docs/RULES_TRACEABILITY.md](docs/RULES_TRACEABILITY.md) and
  [docs/NEXT_STEPS.md](docs/NEXT_STEPS.md) and ask the Ladder Admin.
- **The server decides.** Never let the client write rankings, results,
  challenges' official state or roles. New rule-sensitive behaviour goes in a
  Cloud Function with a transaction and an audit event.
- **Rules are pure functions** with unit tests (Dart in
  `lib/features/*/domain`, JavaScript in `functions/*.js`).
- **Small, complete, tested changes.** One feature or fix per commit.
- **New dependency?** Prefer free and open-source options and record an ADR
  in [docs/DECISIONS.md](docs/DECISIONS.md) *before* adding it.
- **No secrets** in the repository: no service-account keys, `.env` files,
  keystores or `key.properties`.
- **Never rewrite published history or force-push.**

## Making a change

1. Create a branch from `main` (e.g. `feature/edit-profile`).
2. Write or update tests first where practical.
3. Implement the change following the feature layout:

   ```text
   lib/features/<feature>/{domain,data,application,presentation}
   ```

4. If you changed server behaviour: update `functions/`, its tests,
   `firestore.rules` and `tests/rules` as needed, and an emulator check in
   `scripts/`.
5. If you added user-visible text that should be translated, add it to
   `lib/l10n/app_en.arb` and the Kiswahili and Luganda files.
6. Run all checks:

   ```bash
   dart format lib test
   flutter analyze
   flutter test
   (cd functions && npm test)
   (cd tests/rules && npm test)
   ```

7. Update the documentation:
   - always [docs/PROGRESS.md](docs/PROGRESS.md) and
     [docs/NEXT_STEPS.md](docs/NEXT_STEPS.md);
   - [docs/CLOUD_FUNCTIONS.md](docs/CLOUD_FUNCTIONS.md),
     [docs/DATA_MODEL.md](docs/DATA_MODEL.md),
     [docs/SECURITY.md](docs/SECURITY.md) or
     [docs/USER_GUIDE.md](docs/USER_GUIDE.md) when those areas change.
8. Commit with a clear message in the conventional style used in the
   history, for example:

   ```text
   feat(challenges): add calendar export for accepted matches
   fix(rules): deny Admin edits to results
   docs: describe the dispute workflow
   ```

9. Open a pull request into `main`. CI must pass (formatting, analysis,
   Flutter tests, Functions tests, rules tests).

## Code style

- Dart: `dart format`, the lints in `analysis_options.yaml`, small widgets,
  `const` where possible, shared tokens from `lib/app/theme/app_tokens.dart`
  instead of literal colours and spacing.
- Write for people: clear user-facing messages that say what happened and
  what to do next.
- Accessibility: 48 px touch targets, semantics labels for icons and charts,
  layouts that work at 200 % text size.
- JavaScript: plain CommonJS, one rule per pure module, `HttpsError` with a
  helpful message for every refusal.

## Reporting bugs and ideas

Open a GitHub issue with what you did, what you expected and what happened
(screenshots help). Report security problems privately to the maintainers;
see [docs/SECURITY.md](docs/SECURITY.md).
