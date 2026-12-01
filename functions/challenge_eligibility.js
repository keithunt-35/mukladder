// Server-side challenge placement rules.
//
// Mirrors lib/features/challenges/domain/challenge_rules.dart so the trusted
// backend enforces the same provisional rules as the app:
//   - MUK Ladder Rules, 2025, Rules 2–3: a Normal challenge may target at
//     most four positions above; placed between 6 a.m. and 8 p.m.; scheduled
//     from the next day up to three days ahead.
//   - Rules 5–6: the winner of a confirmed match may not place another
//     challenge for two days.
//   - G.O.D. challenges: same time window and scheduling window; mutual
//     consent is handled by the challenged player's acceptance. Exact
//     eligibility is still pending (see docs/RULES_TRACEABILITY.md).
//
// All day and hour calculations use Africa/Kampala (UTC+3, no DST).

const KAMPALA_OFFSET_MS = 3 * 60 * 60 * 1000;
const DAY_MS = 24 * 60 * 60 * 1000;
const COOLDOWN_MS = 2 * DAY_MS;
const MAX_NORMAL_POSITIONS_ABOVE = 4;
const PLACEMENT_START_HOUR = 6;
const PLACEMENT_END_HOUR = 20;

class ChallengeEligibilityError extends Error {
  constructor(message) {
    super(message);
    this.name = 'ChallengeEligibilityError';
  }
}

function kampalaDayNumber(date) {
  return Math.floor((date.getTime() + KAMPALA_OFFSET_MS) / DAY_MS);
}

function kampalaHour(date) {
  return new Date(date.getTime() + KAMPALA_OFFSET_MS).getUTCHours();
}

function assertValidDate(value, message) {
  if (!(value instanceof Date) || Number.isNaN(value.getTime())) {
    throw new ChallengeEligibilityError(message);
  }
}

/**
 * Throws ChallengeEligibilityError when a challenge may not be placed.
 *
 * @param {object} input
 * @param {'normal'|'god'} input.type
 * @param {string} input.challengerId
 * @param {string} input.challengedId
 * @param {Object<string, number>} input.currentPositions playerId -> position
 * @param {Date} input.requestedAt trusted server time
 * @param {Date} input.proposedDate requested match date
 * @param {Date|null} [input.cooldownStartedAt] challenger's last win stamp
 */
function validateChallengePlacement({
  type,
  challengerId,
  challengedId,
  currentPositions,
  requestedAt,
  proposedDate,
  cooldownStartedAt = null,
}) {
  if (type !== 'normal' && type !== 'god') {
    throw new ChallengeEligibilityError('Unknown challenge type.');
  }
  if (!challengerId || !challengedId) {
    throw new ChallengeEligibilityError('Both players are required.');
  }
  if (challengerId === challengedId) {
    throw new ChallengeEligibilityError('You cannot challenge yourself.');
  }
  assertValidDate(requestedAt, 'A valid request time is required.');
  assertValidDate(proposedDate, 'A challenge must include a proposed match date.');

  const challengerPosition = currentPositions?.[challengerId];
  const challengedPosition = currentPositions?.[challengedId];
  if (!Number.isInteger(challengerPosition) || !Number.isInteger(challengedPosition)) {
    throw new ChallengeEligibilityError(
      'Both players must have a current ladder position.',
    );
  }

  if (type === 'normal') {
    if (challengedPosition >= challengerPosition) {
      throw new ChallengeEligibilityError(
        'A challenge must target a player ranked above the challenger.',
      );
    }
    if (challengerPosition - challengedPosition > MAX_NORMAL_POSITIONS_ABOVE) {
      throw new ChallengeEligibilityError(
        'A Normal challenge may target at most four positions above.',
      );
    }
  }

  const hour = kampalaHour(requestedAt);
  if (hour < PLACEMENT_START_HOUR || hour >= PLACEMENT_END_HOUR) {
    throw new ChallengeEligibilityError(
      'Challenges must be placed between 6:00 a.m. and 8:00 p.m.',
    );
  }

  const daysAhead = kampalaDayNumber(proposedDate) - kampalaDayNumber(requestedAt);
  if (daysAhead < 1 || daysAhead > 3) {
    throw new ChallengeEligibilityError(
      'A match must be scheduled from the next day up to three days ahead.',
    );
  }

  if (cooldownStartedAt != null) {
    assertValidDate(cooldownStartedAt, 'Invalid cooldown timestamp.');
    if (requestedAt.getTime() - cooldownStartedAt.getTime() < COOLDOWN_MS) {
      throw new ChallengeEligibilityError(
        'The challenger must wait two days before placing another challenge.',
      );
    }
  }

  return { challengerPosition, challengedPosition };
}

/**
 * MUK Ladder Rules, 2025, Rules 5–6: completed results must be received on
 * the match day before 8:00 p.m. Kampala time. Throws
 * ChallengeEligibilityError otherwise.
 *
 * @param {object} input
 * @param {Date} input.matchDate the challenge's agreed match date
 * @param {Date} input.submittedAt trusted server time
 */
function validateResultSubmissionTime({ matchDate, submittedAt }) {
  assertValidDate(matchDate, 'The challenge has no valid match date.');
  assertValidDate(submittedAt, 'A valid submission time is required.');
  if (
    kampalaDayNumber(submittedAt) !== kampalaDayNumber(matchDate) ||
    kampalaHour(submittedAt) >= PLACEMENT_END_HOUR
  ) {
    throw new ChallengeEligibilityError(
      'Completed results must be received on the match day before 8:00 p.m.',
    );
  }
}

module.exports = {
  ChallengeEligibilityError,
  validateChallengePlacement,
  validateResultSubmissionTime,
};
