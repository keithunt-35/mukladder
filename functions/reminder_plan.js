// Plans match reminders from accepted challenges. Pure: no Firebase imports.
//
// Reminder times are app conveniences, not ladder rules (ADR-016):
//   - 'dayBefore'    at 18:00 Kampala for matches tomorrow
//   - 'matchDay'     at 07:00 Kampala for matches today
//   - 'resultDue'    at 17:00 Kampala for matches today with no result yet
// The 8 p.m. result deadline itself comes from the official rules.

const KAMPALA_OFFSET_MS = 3 * 60 * 60 * 1000; // UTC+3, no daylight saving.
const DAY_MS = 24 * 60 * 60 * 1000;

function kampalaDayKey(date) {
  return new Date(date.getTime() + KAMPALA_OFFSET_MS).toISOString().slice(0, 10);
}

function kampalaHour(date) {
  return new Date(date.getTime() + KAMPALA_OFFSET_MS).getUTCHours();
}

/** Which reminder the 07:00 / 17:00 / 18:00 job sends; null otherwise. */
function reminderKindForKampalaHour(hour) {
  return { 7: 'matchDay', 17: 'resultDue', 18: 'dayBefore' }[hour] ?? null;
}

const REMINDERS = {
  dayBefore: {
    dayOffset: 1,
    title: 'Match tomorrow',
    body: (name) => `Your ladder match against ${name} is tomorrow.`,
  },
  matchDay: {
    dayOffset: 0,
    title: 'Match day',
    body: (name) =>
      `You play ${name} today. Submit the score in MUKLadder before 8:00 p.m.`,
  },
  resultDue: {
    dayOffset: 0,
    title: 'Submit your score',
    body: (name) =>
      `No score yet for your match against ${name}. ` +
      'Submit it before 8:00 p.m. today.',
  },
};

/**
 * @param {object} input
 * @param {'dayBefore'|'matchDay'|'resultDue'} input.kind
 * @param {Date} input.now
 * @param {Array<{id: string, challengerId: string, challengedId: string,
 *   status: string, proposedDate: Date|null, resultId?: string|null}>} input.challenges
 * @param {Record<string, string>} input.namesById
 * @returns {Array<{id: string, recipientId: string, challengeId: string,
 *   type: string, title: string, body: string}>}
 */
function planMatchReminders({ kind, now, challenges, namesById = {} }) {
  const reminder = REMINDERS[kind];
  if (!reminder) {
    throw new Error(`Unknown reminder kind: ${kind}`);
  }
  const targetDay = kampalaDayKey(new Date(now.getTime() + reminder.dayOffset * DAY_MS));
  const planned = [];
  for (const challenge of challenges) {
    if (challenge.status !== 'accepted' || !(challenge.proposedDate instanceof Date)) {
      continue;
    }
    if (kampalaDayKey(challenge.proposedDate) !== targetDay) {
      continue;
    }
    if (kind === 'resultDue' && challenge.resultId) {
      continue;
    }
    const pairs = [
      [challenge.challengerId, challenge.challengedId],
      [challenge.challengedId, challenge.challengerId],
    ];
    for (const [recipientId, opponentId] of pairs) {
      planned.push({
        // Deterministic so a retried job does not send duplicates.
        id: `reminder_${kind}_${challenge.id}_${recipientId}`,
        recipientId,
        challengeId: challenge.id,
        type: `matchReminder_${kind}`,
        title: reminder.title,
        body: reminder.body(namesById[opponentId] || 'your opponent'),
      });
    }
  }
  return planned;
}

const ANNOUNCEMENT_TITLE_MAX = 80;
const ANNOUNCEMENT_BODY_MAX = 500;

/** Trims and validates an Admin announcement; throws Error with a message. */
function validateAnnouncement(data) {
  const title = typeof data?.title === 'string' ? data.title.trim() : '';
  const body = typeof data?.body === 'string' ? data.body.trim() : '';
  if (!title) throw new Error('Add a title for the announcement.');
  if (!body) throw new Error('Add a message for the announcement.');
  if (title.length > ANNOUNCEMENT_TITLE_MAX) {
    throw new Error(`Keep the title to ${ANNOUNCEMENT_TITLE_MAX} characters.`);
  }
  if (body.length > ANNOUNCEMENT_BODY_MAX) {
    throw new Error(`Keep the message to ${ANNOUNCEMENT_BODY_MAX} characters.`);
  }
  return { title, body };
}

module.exports = {
  ANNOUNCEMENT_BODY_MAX,
  ANNOUNCEMENT_TITLE_MAX,
  kampalaDayKey,
  kampalaHour,
  planMatchReminders,
  reminderKindForKampalaHour,
  validateAnnouncement,
};
