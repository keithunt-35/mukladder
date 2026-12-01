// Validates an Admin's decision on a disputed result. Pure.
//
// The official rules do not say how disputes are settled, so the app gives
// the Admin three neutral tools and records a written reason for each
// (ADR-023): uphold the submitted score, correct it, or void the match
// (no ranking change). Which outcome applies is the Admin's decision.

const { calculateMatchWinner } = require('./ranking_engine');

const DECISIONS = ['uphold', 'correct', 'void'];
const REASON_MIN = 5;
const REASON_MAX = 500;

class DisputeDecisionError extends Error {}

function validateDisputeDecision(data) {
  const decision = data?.decision;
  if (!DECISIONS.includes(decision)) {
    throw new DisputeDecisionError('Choose uphold, correct or void.');
  }
  const reason = typeof data?.reason === 'string' ? data.reason.trim() : '';
  if (reason.length < REASON_MIN) {
    throw new DisputeDecisionError('Write a short reason for the decision.');
  }
  if (reason.length > REASON_MAX) {
    throw new DisputeDecisionError(`Keep the reason to ${REASON_MAX} characters.`);
  }
  if (decision !== 'correct') {
    return { decision, reason, correctedScore: null };
  }
  const correctedScore = typeof data?.correctedScore === 'string'
    ? data.correctedScore.split(',').map((set) => set.trim()).join(', ')
    : '';
  try {
    calculateMatchWinner(correctedScore);
  } catch {
    throw new DisputeDecisionError(
      'Enter the corrected score with the challenger first, such as 6-4, 6-3, with a clear winner.',
    );
  }
  return { decision, reason, correctedScore };
}

module.exports = {
  DECISIONS,
  DisputeDecisionError,
  REASON_MAX,
  validateDisputeDecision,
};
