// Decides how a self-service account deletion is carried out. Pure.
//
// Personal data (profile, email, photo, device tokens, notifications) is
// always removed. Match records keep only the anonymous user id so the
// ranking history stays auditable. Ladder positions are never changed here:
// the official rules do not say what happens to a departing player's
// position, so the Admin is notified to decide (see RULES_TRACEABILITY.md).

const OPEN_CHALLENGE_STATUSES = ['pending', 'accepted', 'alternativeDateProposed'];

const FORMER_PLAYER_NAME = 'Former player';

/**
 * @param {object} input
 * @param {object|undefined} input.user users/{uid} data
 * @param {number|null} input.rankingPosition current ladder position, if any
 * @param {number} input.openChallengeCount challenges still in progress
 * @param {number} input.adminCount admins in the project, including this user
 * @returns {{ allowed: false, reason: string } |
 *   { allowed: true, keepAnonymisedPlayer: boolean, notifyAdmins: boolean }}
 */
function planAccountDeletion({ user, rankingPosition, openChallengeCount, adminCount }) {
  if (user?.role === 'admin' && adminCount <= 1) {
    return {
      allowed: false,
      reason: 'You are the only Ladder Admin. Make another account Admin before deleting yours.',
    };
  }
  if (openChallengeCount > 0) {
    return {
      allowed: false,
      reason:
        'You have challenges in progress. Finish, decline or wait for them to ' +
        'close before deleting your account.',
    };
  }
  const ranked = Number.isInteger(rankingPosition);
  return {
    allowed: true,
    // A ranked player's slot stays (renamed) until the Admin decides.
    keepAnonymisedPlayer: ranked,
    notifyAdmins: ranked,
  };
}

module.exports = {
  FORMER_PLAYER_NAME,
  OPEN_CHALLENGE_STATUSES,
  planAccountDeletion,
};
