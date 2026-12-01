// Whether callable functions reject requests without a valid App Check
// token. Off unless ENFORCE_APP_CHECK=true is set for the deployment
// (functions/.env), because enforcement only works once the app is
// registered for App Check in Firebase Console (ADR-021).
function appCheckEnforced(env = process.env) {
  return String(env.ENFORCE_APP_CHECK ?? '').trim().toLowerCase() === 'true';
}

function callableOptions(env = process.env) {
  const enforce = appCheckEnforced(env);
  // consumeAppCheckToken is not used: tokens stay reusable within their TTL.
  return { enforceAppCheck: enforce };
}

module.exports = { appCheckEnforced, callableOptions };
