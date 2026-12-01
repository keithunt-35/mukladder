const assert = require('node:assert/strict');
const { test } = require('node:test');
const { appCheckEnforced, callableOptions } = require('./app_check');

test('App Check enforcement is off unless explicitly enabled', () => {
  assert.equal(appCheckEnforced({}), false);
  assert.equal(appCheckEnforced({ ENFORCE_APP_CHECK: 'false' }), false);
  assert.equal(appCheckEnforced({ ENFORCE_APP_CHECK: 'yes' }), false);
  assert.equal(appCheckEnforced({ ENFORCE_APP_CHECK: ' TRUE ' }), true);
  assert.deepEqual(callableOptions({ ENFORCE_APP_CHECK: 'true' }), { enforceAppCheck: true });
  assert.deepEqual(callableOptions({}), { enforceAppCheck: false });
});
