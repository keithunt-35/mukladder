const assert = require('node:assert/strict');
const { describe, test } = require('node:test');
const { planAccountDeletion } = require('./account_deletion');

const player = { role: 'player' };

describe('planAccountDeletion', () => {
  test('an unranked player is deleted outright', () => {
    assert.deepEqual(
      planAccountDeletion({ user: player, rankingPosition: null, openChallengeCount: 0, adminCount: 1 }),
      { allowed: true, keepAnonymisedPlayer: false, notifyAdmins: false },
    );
  });

  test('a ranked player keeps an anonymised slot and the Admin is told', () => {
    assert.deepEqual(
      planAccountDeletion({ user: player, rankingPosition: 3, openChallengeCount: 0, adminCount: 1 }),
      { allowed: true, keepAnonymisedPlayer: true, notifyAdmins: true },
    );
  });

  test('open challenges block deletion', () => {
    const plan = planAccountDeletion({ user: player, rankingPosition: 3, openChallengeCount: 1, adminCount: 1 });
    assert.equal(plan.allowed, false);
    assert.match(plan.reason, /challenges in progress/);
  });

  test('the only Admin cannot delete their account; one of two can', () => {
    const admin = { role: 'admin' };
    assert.equal(planAccountDeletion({ user: admin, rankingPosition: null, openChallengeCount: 0, adminCount: 1 }).allowed, false);
    assert.equal(planAccountDeletion({ user: admin, rankingPosition: null, openChallengeCount: 0, adminCount: 2 }).allowed, true);
  });

  test('a missing profile can still be deleted', () => {
    assert.equal(planAccountDeletion({ user: undefined, rankingPosition: null, openChallengeCount: 0, adminCount: 0 }).allowed, true);
  });
});
