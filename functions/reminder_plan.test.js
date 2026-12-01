const assert = require('node:assert/strict');
const { describe, test } = require('node:test');
const {
  kampalaDayKey,
  kampalaHour,
  planMatchReminders,
  reminderKindForKampalaHour,
  validateAnnouncement,
} = require('./reminder_plan');

// 07:00 Kampala on 2 Dec 2026 is 04:00 UTC.
const now = new Date('2026-12-02T04:00:00Z');
// Kampala midnight of a day is 21:00 UTC the previous day.
const kampalaMidnight = (day) => new Date(`2026-12-${String(day - 1).padStart(2, '0')}T21:00:00Z`);
const challenge = (id, day, extra = {}) => ({
  id, challengerId: 'a', challengedId: 'b', status: 'accepted',
  proposedDate: kampalaMidnight(day), ...extra,
});
const names = { a: 'Amina', b: 'Brian' };

describe('kampalaDayKey', () => {
  test('uses Kampala, not UTC, dates', () => {
    assert.equal(kampalaDayKey(new Date('2026-12-01T21:30:00Z')), '2026-12-02');
    assert.equal(kampalaDayKey(new Date('2026-12-01T20:59:00Z')), '2026-12-01');
  });
});

describe('reminder schedule', () => {
  test('maps Kampala hours to reminder kinds', () => {
    assert.equal(kampalaHour(new Date('2026-12-02T04:00:30Z')), 7);
    assert.equal(reminderKindForKampalaHour(7), 'matchDay');
    assert.equal(reminderKindForKampalaHour(17), 'resultDue');
    assert.equal(reminderKindForKampalaHour(18), 'dayBefore');
    assert.equal(reminderKindForKampalaHour(12), null);
  });
});

describe('planMatchReminders', () => {
  test('match-day reminders go to both players with the opponent name', () => {
    const planned = planMatchReminders({
      kind: 'matchDay', now, challenges: [challenge('c1', 2)], namesById: names,
    });
    assert.equal(planned.length, 2);
    assert.deepEqual(planned.map((p) => p.recipientId), ['a', 'b']);
    assert.match(planned[0].body, /You play Brian today/);
    assert.match(planned[1].body, /You play Amina today/);
    assert.equal(planned[0].id, 'reminder_matchDay_c1_a');
    assert.equal(planned[0].type, 'matchReminder_matchDay');
  });

  test('day-before reminders pick tomorrow only', () => {
    const planned = planMatchReminders({
      kind: 'dayBefore', now,
      challenges: [challenge('today', 2), challenge('tomorrow', 3), challenge('later', 4)],
      namesById: names,
    });
    assert.deepEqual([...new Set(planned.map((p) => p.challengeId))], ['tomorrow']);
  });

  test('result-due skips matches that already have a result', () => {
    const planned = planMatchReminders({
      kind: 'resultDue', now,
      challenges: [challenge('done', 2, { resultId: 'r1' }), challenge('open', 2)],
    });
    assert.deepEqual([...new Set(planned.map((p) => p.challengeId))], ['open']);
    assert.match(planned[0].body, /your opponent/);
  });

  test('ignores challenges that are not accepted or have no date', () => {
    const planned = planMatchReminders({
      kind: 'matchDay', now,
      challenges: [
        challenge('p', 2, { status: 'pending' }),
        challenge('x', 2, { proposedDate: null }),
      ],
    });
    assert.equal(planned.length, 0);
  });

  test('rejects unknown kinds', () => {
    assert.throws(() => planMatchReminders({ kind: 'weekly', now, challenges: [] }));
  });
});

describe('validateAnnouncement', () => {
  test('trims title and body', () => {
    assert.deepEqual(validateAnnouncement({ title: '  Courts closed ', body: ' Rain. ' }), {
      title: 'Courts closed', body: 'Rain.',
    });
  });

  test('requires both fields and limits length', () => {
    assert.throws(() => validateAnnouncement({ title: '', body: 'x' }), /title/);
    assert.throws(() => validateAnnouncement({ title: 'x', body: '   ' }), /message/);
    assert.throws(() => validateAnnouncement({ title: 'x'.repeat(81), body: 'x' }), /80/);
    assert.throws(() => validateAnnouncement({ title: 'x', body: 'x'.repeat(501) }), /500/);
    assert.throws(() => validateAnnouncement(null), /title/);
  });
});
