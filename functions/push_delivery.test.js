const test = require('node:test');
const assert = require('node:assert');
const { buildPushMessage, tokensToRemove } = require('./push_delivery');

test('builds a multicast message with title, body and data', () => {
  const message = buildPushMessage(
    { title: 'Confirm match result', body: 'Score 6-4', type: 'matchResultSubmitted', entityId: 'r1' },
    ['a', 'b', 'a', ''],
  );
  assert.deepStrictEqual(message.tokens, ['a', 'b']);
  assert.deepStrictEqual(message.notification, { title: 'Confirm match result', body: 'Score 6-4' });
  assert.deepStrictEqual(message.data, { type: 'matchResultSubmitted', entityId: 'r1' });
});

test('returns null without tokens or a title', () => {
  assert.strictEqual(buildPushMessage({ title: 'Hi' }, []), null);
  assert.strictEqual(buildPushMessage({ title: '  ' }, ['a']), null);
});

test('truncates very long text', () => {
  const message = buildPushMessage({ title: 'x'.repeat(500), body: 'y'.repeat(900) }, ['a']);
  assert.strictEqual(message.notification.title.length, 120);
  assert.strictEqual(message.notification.body.length, 400);
});

test('removes only permanently invalid tokens', () => {
  const stale = tokensToRemove(['a', 'b', 'c'], [
    { success: true },
    { success: false, error: { code: 'messaging/registration-token-not-registered' } },
    { success: false, error: { code: 'messaging/internal-error' } },
  ]);
  assert.deepStrictEqual(stale, ['b']);
});
