// Pure helpers for turning an in-app notification document into a push
// message and cleaning up dead device tokens. Kept free of Firebase imports so
// they can be unit-tested with node --test.

// FCM error codes that mean the token will never work again.
const PERMANENT_TOKEN_ERRORS = new Set([
  'messaging/registration-token-not-registered',
  'messaging/invalid-registration-token',
  'messaging/invalid-argument',
]);

const MAX_TITLE_LENGTH = 120;
const MAX_BODY_LENGTH = 400;

function truncate(value, max) {
  const text = typeof value === 'string' ? value.trim() : '';
  return text.length > max ? `${text.slice(0, max - 1)}…` : text;
}

/**
 * Builds an FCM multicast message, or returns null when there is nothing
 * sensible to send.
 */
function buildPushMessage(notification, tokens) {
  const uniqueTokens = [...new Set((tokens ?? []).filter(
    (token) => typeof token === 'string' && token.length > 0,
  ))];
  const title = truncate(notification?.title, MAX_TITLE_LENGTH);
  if (uniqueTokens.length === 0 || title.length === 0) {
    return null;
  }
  const data = {};
  if (typeof notification.type === 'string') data.type = notification.type;
  if (typeof notification.entityId === 'string') {
    data.entityId = notification.entityId;
  }
  return {
    tokens: uniqueTokens,
    notification: {
      title,
      body: truncate(notification.body, MAX_BODY_LENGTH),
    },
    data,
    android: { priority: 'high' },
  };
}

/**
 * Returns the tokens whose send failed with a permanent error, given the
 * tokens in send order and FCM's per-token responses.
 */
function tokensToRemove(tokens, responses) {
  const stale = [];
  (responses ?? []).forEach((response, index) => {
    const code = response?.error?.code;
    if (!response?.success && PERMANENT_TOKEN_ERRORS.has(code)) {
      stale.push(tokens[index]);
    }
  });
  return stale;
}

module.exports = { buildPushMessage, tokensToRemove };
