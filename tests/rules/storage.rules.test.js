// Storage security-rules tests for profile photos.
const { after, before, describe, test } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const { getBytes, ref, uploadBytes } = require('firebase/storage');

let env;
const jpeg = { contentType: 'image/jpeg' };
const smallImage = new Uint8Array(1024);

const storage = (uid) =>
  uid ? env.authenticatedContext(uid).storage() : env.unauthenticatedContext().storage();
const photo = (uid, owner = uid) => ref(storage(uid), `profilePhotos/${owner}/profile.jpg`);

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-mukladder',
    storage: {
      rules: fs.readFileSync(path.join(__dirname, '..', '..', 'storage.rules'), 'utf8'),
    },
  });
});

after(async () => {
  await env?.cleanup();
});

describe('profile photos', () => {
  test('a user can upload their own JPEG photo', async () => {
    await assertSucceeds(uploadBytes(photo('alice'), smallImage, jpeg));
  });

  test("a user cannot upload someone else's photo", async () => {
    await assertFails(uploadBytes(photo('bob', 'alice'), smallImage, jpeg));
  });

  test('only JPEG images are accepted', async () => {
    await assertFails(uploadBytes(photo('alice'), smallImage, { contentType: 'image/png' }));
  });

  test('photos over 5 MB are refused', async () => {
    const tooBig = new Uint8Array(5 * 1024 * 1024 + 1);
    await assertFails(uploadBytes(photo('alice'), tooBig, jpeg));
  });

  test('signed-in users can view photos; signed-out visitors cannot', async () => {
    await uploadBytes(photo('alice'), smallImage, jpeg);
    await assertSucceeds(getBytes(photo('bob', 'alice')));
    await assertFails(getBytes(photo(null, 'alice')));
  });
});
