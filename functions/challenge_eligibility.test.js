const test = require('node:test');
const assert = require('node:assert');
const {
  ChallengeEligibilityError,
  validateChallengePlacement,
  validateResultSubmissionTime,
} = require('./challenge_eligibility');

// 10:00 Kampala on Thu 5 Nov 2026.
const requestedAt = new Date('2026-11-05T07:00:00Z');
// Fri 6 Nov 2026, local midnight in Kampala.
const tomorrow = new Date('2026-11-05T21:00:00Z');
const positions = { p1: 1, p2: 2, p3: 3, p4: 4, p5: 5, p6: 6 };

function place(overrides = {}) {
  return validateChallengePlacement({
    type: 'normal',
    challengerId: 'p5',
    challengedId: 'p1',
    currentPositions: positions,
    requestedAt,
    proposedDate: tomorrow,
    ...overrides,
  });
}

function assertRejected(overrides, pattern) {
  assert.throws(
    () => place(overrides),
    (error) => error instanceof ChallengeEligibilityError && pattern.test(error.message),
  );
}

test('allows a Normal challenge exactly four positions above', () => {
  assert.deepStrictEqual(place(), { challengerPosition: 5, challengedPosition: 1 });
});

test('rejects a Normal challenge more than four positions above', () => {
  assertRejected({ challengerId: 'p6' }, /at most four positions/);
});

test('rejects challenging a player ranked below or yourself', () => {
  assertRejected({ challengerId: 'p1', challengedId: 'p2' }, /ranked above/);
  assertRejected({ challengedId: 'p5' }, /yourself/);
});

test('rejects players without a ladder position', () => {
  assertRejected({ challengedId: 'ghost' }, /ladder position/);
});

test('enforces the 6 a.m. to 8 p.m. Kampala placement window', () => {
  // 05:59 Kampala
  assertRejected({ requestedAt: new Date('2026-11-05T02:59:00Z') }, /6:00 a\.m\./);
  // 20:00 Kampala
  assertRejected({ requestedAt: new Date('2026-11-05T17:00:00Z') }, /6:00 a\.m\./);
  // 06:00 and 19:59 Kampala are allowed
  place({ requestedAt: new Date('2026-11-05T03:00:00Z') });
  place({ requestedAt: new Date('2026-11-05T16:59:00Z') });
});

test('requires a match date from the next day to three days ahead', () => {
  assertRejected({ proposedDate: new Date('2026-11-05T12:00:00Z') }, /next day/);
  // Sun 8 Nov Kampala is allowed, Mon 9 Nov is not.
  place({ proposedDate: new Date('2026-11-08T09:00:00Z') });
  assertRejected({ proposedDate: new Date('2026-11-09T09:00:00Z') }, /next day/);
});

test('enforces the two-day winner cooldown', () => {
  assertRejected(
    { cooldownStartedAt: new Date('2026-11-04T08:00:00Z') },
    /wait two days/,
  );
  place({ cooldownStartedAt: new Date('2026-11-03T07:00:00Z') });
});

test('G.O.D. challenges skip the position range but keep time rules', () => {
  place({ type: 'god', challengerId: 'p6', challengedId: 'p1' });
  place({ type: 'god', challengerId: 'p1', challengedId: 'p6' });
  assertRejected(
    { type: 'god', requestedAt: new Date('2026-11-05T18:00:00Z') },
    /6:00 a\.m\./,
  );
});

test('rejects unknown challenge types', () => {
  assertRejected({ type: 'casual' }, /Unknown challenge type/);
});

test('accepts results on the match day before 8 p.m. Kampala', () => {
  // Match day Fri 6 Nov (Kampala midnight is 21:00Z on 5 Nov).
  validateResultSubmissionTime({
    matchDate: tomorrow,
    submittedAt: new Date('2026-11-06T16:59:00Z'), // 19:59 Kampala
  });
  validateResultSubmissionTime({
    matchDate: tomorrow,
    submittedAt: new Date('2026-11-05T21:00:00Z'), // 00:00 Kampala
  });
});

test('rejects results at or after 8 p.m. or on another day', () => {
  const late = () =>
    validateResultSubmissionTime({
      matchDate: tomorrow,
      submittedAt: new Date('2026-11-06T17:00:00Z'), // 20:00 Kampala
    });
  const early = () =>
    validateResultSubmissionTime({
      matchDate: tomorrow,
      submittedAt: new Date('2026-11-05T20:59:00Z'), // 23:59 Thu Kampala
    });
  assert.throws(late, ChallengeEligibilityError);
  assert.throws(early, ChallengeEligibilityError);
});
