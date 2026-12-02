# Security-rules tests

Automated tests for [`firestore.rules`](../../firestore.rules) and
[`storage.rules`](../../storage.rules), using
`@firebase/rules-unit-testing` 5 and the `firebase` 12 web SDK with Node's
built-in `node:test` runner (ADR-013).

| File | Covers |
|---|---|
| `firestore.rules.test.js` | users, push tokens, players, ranking history, challenges, results (including no direct Admin edits), rankings, points, announcements, audit, notifications |
| `storage.rules.test.js` | profile photo upload, type and size limits, viewing |

Each test checks both what **is** allowed and what is **denied**, for
players, pending players, Admins, Treasurers and signed-out visitors.

## Run

Needs Node 22, Java 21+ and the Firebase CLI.

```bash
npm ci
npm test
```

`npm test` runs `firebase emulators:exec --project demo-mukladder --only
firestore,storage "node --test"`, which starts the emulators, runs the tests
and stops them. The `demo-` project id means nothing can reach a real
project. CI runs the same command.

## Adding a test

Seed data in `beforeEach` with `env.withSecurityRulesDisabled(...)`, then use
`assertSucceeds` / `assertFails` with a context for the user being tested:
`db('alice')`, `db('admin')`, `db(null)` for signed out. When you change a
rule, add the denied case too, and try loosening the rule once to see the
test fail.
