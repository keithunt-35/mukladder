const assert = require('node:assert/strict');
const { describe, test } = require('node:test');
const { validateDisputeDecision } = require('./dispute_resolution');

describe('validateDisputeDecision', () => {
  test('uphold and void need only a reason', () => {
    assert.deepEqual(validateDisputeDecision({ decision: 'uphold', reason: ' Both agreed on review ' }), {
      decision: 'uphold', reason: 'Both agreed on review', correctedScore: null,
    });
    assert.equal(validateDisputeDecision({ decision: 'void', reason: 'Match not played' }).decision, 'void');
  });

  test('correct needs a valid score with a clear winner, normalised', () => {
    assert.equal(
      validateDisputeDecision({ decision: 'correct', reason: 'Umpire sheet', correctedScore: '4-6,6-3 , 6-2' }).correctedScore,
      '4-6, 6-3, 6-2',
    );
    assert.throws(() => validateDisputeDecision({ decision: 'correct', reason: 'Umpire sheet', correctedScore: '6-4, 4-6' }), /clear winner/);
    assert.throws(() => validateDisputeDecision({ decision: 'correct', reason: 'Umpire sheet' }), /clear winner/);
  });

  test('rejects unknown decisions and missing or long reasons', () => {
    assert.throws(() => validateDisputeDecision({ decision: 'replay', reason: 'xxxxxx' }), /uphold, correct or void/);
    assert.throws(() => validateDisputeDecision({ decision: 'void', reason: 'no' }), /reason/);
    assert.throws(() => validateDisputeDecision({ decision: 'void', reason: 'x'.repeat(501) }), /500/);
    assert.throws(() => validateDisputeDecision(null), /uphold/);
  });
});
