// Firestore security-rules tests. Run with `npm test` in tests/rules, which
// starts the emulators through `firebase emulators:exec`.
const { after, before, beforeEach, describe, test } = require('node:test');
const fs = require('node:fs');
const path = require('node:path');
const {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} = require('@firebase/rules-unit-testing');
const {
  Timestamp,
  addDoc,
  collection,
  deleteDoc,
  doc,
  getDoc,
  serverTimestamp,
  setDoc,
  updateDoc,
} = require('firebase/firestore');

const PROJECT_ID = 'demo-mukladder';
let env;

const people = {
  admin: { role: 'admin', registrationStatus: 'approved' },
  treasurer: { role: 'treasurer', registrationStatus: 'approved' },
  alice: { role: 'player', registrationStatus: 'approved' },
  bob: { role: 'player', registrationStatus: 'approved' },
  carol: { role: 'player', registrationStatus: 'approved' },
  pending: { role: 'player', registrationStatus: 'pending' },
};

const db = (uid) =>
  uid ? env.authenticatedContext(uid).firestore() : env.unauthenticatedContext().firestore();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: PROJECT_ID,
    firestore: {
      rules: fs.readFileSync(path.join(__dirname, '..', '..', 'firestore.rules'), 'utf8'),
    },
  });
});

after(async () => {
  await env?.cleanup();
});

beforeEach(async () => {
  await env.clearFirestore();
  await env.withSecurityRulesDisabled(async (context) => {
    const admin = context.firestore();
    const now = Timestamp.now();
    for (const [uid, profile] of Object.entries(people)) {
      await setDoc(doc(admin, 'users', uid), {
        uid,
        displayName: uid,
        email: `${uid}@example.test`,
        status: 'active',
        ...profile,
      });
      await setDoc(doc(admin, 'players', uid), {
        userId: uid,
        displayName: uid,
        active: profile.registrationStatus === 'approved',
        registrationStatus: profile.registrationStatus,
      });
    }
    await setDoc(doc(admin, 'rankings', 'alice'), { playerId: 'alice', position: 1 });
    await setDoc(doc(admin, 'rankings', 'bob'), { playerId: 'bob', position: 2 });
    // bob challenged alice; alice has not answered yet.
    await setDoc(doc(admin, 'challenges', 'pending1'), {
      challengerId: 'bob', challengedId: 'alice', type: 'normal',
      status: 'pending', createdAt: now,
    });
    // An accepted challenge with a submitted result by bob.
    await setDoc(doc(admin, 'challenges', 'accepted1'), {
      challengerId: 'bob', challengedId: 'alice', type: 'normal',
      status: 'accepted', createdAt: now, resultId: 'result1',
    });
    await setDoc(doc(admin, 'results', 'result1'), {
      challengeId: 'accepted1', submittedBy: 'bob', score: '6-4, 6-3',
      status: 'submitted', submittedAt: now,
    });
    await setDoc(doc(admin, 'notifications', 'n1'), {
      recipientId: 'alice', title: 'Confirm match result', body: 'Score 6-4, 6-3',
      createdAt: now,
    });
    await setDoc(doc(admin, 'playerPoints', 'alice'), { total: 3 });
    await setDoc(doc(admin, 'auditEvents', 'a1'), { type: 'test' });
    await setDoc(doc(admin, 'players', 'alice', 'rankingHistory', 'h1'), {
      position: 1, previousPosition: 2, reason: 'match', effectiveAt: now,
    });
  });
});

describe('users', () => {
  const newProfile = (overrides = {}) => ({
    uid: 'newbie', displayName: 'New Player', email: 'newbie@example.test',
    role: 'player', status: 'active', registrationStatus: 'notRequested',
    joinRequestStatus: 'notRequested', paymentStatus: 'pending',
    createdAt: serverTimestamp(), updatedAt: serverTimestamp(), ...overrides,
  });

  test('a new user can create their own player profile', async () => {
    await assertSucceeds(setDoc(doc(db('newbie'), 'users', 'newbie'), newProfile()));
  });

  test('a new user cannot give themselves the admin role', async () => {
    await assertFails(setDoc(doc(db('newbie'), 'users', 'newbie'), newProfile({ role: 'admin' })));
  });

  test('a new user cannot mark themselves approved', async () => {
    await assertFails(
      setDoc(doc(db('newbie'), 'users', 'newbie'), newProfile({ registrationStatus: 'approved' })),
    );
  });

  test('a user can rename themselves but not change their role', async () => {
    await assertSucceeds(
      updateDoc(doc(db('alice'), 'users', 'alice'), {
        displayName: 'Alice A', updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(updateDoc(doc(db('alice'), 'users', 'alice'), { role: 'admin' }));
  });

  test("players cannot read another user's profile; admins can", async () => {
    await assertFails(getDoc(doc(db('alice'), 'users', 'bob')));
    await assertSucceeds(getDoc(doc(db('admin'), 'users', 'bob')));
  });

  test('nobody can delete a user profile', async () => {
    await assertFails(deleteDoc(doc(db('admin'), 'users', 'alice')));
  });
});

describe('players', () => {
  test('approved members can see other players; pending users cannot', async () => {
    await assertSucceeds(getDoc(doc(db('alice'), 'players', 'bob')));
    await assertFails(getDoc(doc(db('pending'), 'players', 'bob')));
  });

  test('a player can change their photo but not activate themselves', async () => {
    await assertSucceeds(
      updateDoc(doc(db('pending'), 'players', 'pending'), {
        photoUrl: 'https://example.test/p.jpg', updatedAt: serverTimestamp(),
      }),
    );
    await assertFails(updateDoc(doc(db('pending'), 'players', 'pending'), { active: true }));
  });

  test('activity timestamps must be server time', async () => {
    await assertFails(
      updateDoc(doc(db('alice'), 'players', 'alice'), {
        lastActivityAt: Timestamp.fromDate(new Date('2030-01-01')),
      }),
    );
    await assertSucceeds(
      updateDoc(doc(db('alice'), 'players', 'alice'), { lastActivityAt: serverTimestamp() }),
    );
  });
});

describe('challenges', () => {
  test('clients cannot create challenges directly (createChallenge only)', async () => {
    await assertFails(
      addDoc(collection(db('bob'), 'challenges'), {
        challengerId: 'bob', challengedId: 'alice', type: 'normal',
        status: 'pending', createdAt: serverTimestamp(),
      }),
    );
  });

  test('participants can read a challenge; others cannot', async () => {
    await assertSucceeds(getDoc(doc(db('alice'), 'challenges', 'pending1')));
    await assertFails(getDoc(doc(db('carol'), 'challenges', 'pending1')));
  });

  test('the challenged player can accept', async () => {
    await assertSucceeds(
      updateDoc(doc(db('alice'), 'challenges', 'pending1'), {
        status: 'accepted', respondedAt: serverTimestamp(),
      }),
    );
  });

  test('the challenger cannot accept their own challenge', async () => {
    await assertFails(
      updateDoc(doc(db('bob'), 'challenges', 'pending1'), {
        status: 'accepted', respondedAt: serverTimestamp(),
      }),
    );
  });

  test('a response cannot also change the opponent', async () => {
    await assertFails(
      updateDoc(doc(db('alice'), 'challenges', 'pending1'), {
        status: 'accepted', respondedAt: serverTimestamp(), challengerId: 'carol',
      }),
    );
  });

  test('clients cannot complete a challenge or attach a result', async () => {
    await assertFails(updateDoc(doc(db('alice'), 'challenges', 'accepted1'), { status: 'completed' }));
    await assertFails(
      updateDoc(doc(db('bob'), 'challenges', 'accepted1'), {
        resultId: 'other', resultSubmittedAt: serverTimestamp(),
      }),
    );
  });
});

describe('results', () => {
  test('clients cannot create results directly (submitMatchResult only)', async () => {
    await assertFails(
      setDoc(doc(db('bob'), 'results', 'result2'), {
        challengeId: 'accepted1', submittedBy: 'bob', score: '6-4, 6-3',
        status: 'submitted', submittedAt: serverTimestamp(),
      }),
    );
  });

  test('the opponent can dispute a submitted score', async () => {
    await assertSucceeds(
      updateDoc(doc(db('alice'), 'results', 'result1'), {
        status: 'disputed', reviewedBy: 'alice', reviewedAt: serverTimestamp(),
        updatedAt: serverTimestamp(),
      }),
    );
  });

  test('the submitter cannot dispute their own score', async () => {
    await assertFails(
      updateDoc(doc(db('bob'), 'results', 'result1'), {
        status: 'disputed', reviewedBy: 'bob', reviewedAt: serverTimestamp(),
      }),
    );
  });

  test('clients cannot confirm a result (confirmMatchResult only)', async () => {
    await assertFails(
      updateDoc(doc(db('alice'), 'results', 'result1'), {
        status: 'confirmed', reviewedBy: 'alice', reviewedAt: serverTimestamp(),
      }),
    );
  });

  test('Admins cannot change a result directly (resolveDisputedResult only)', async () => {
    await assertFails(
      updateDoc(doc(db('admin'), 'results', 'result1'), { status: 'confirmed' }),
    );
    await assertFails(updateDoc(doc(db('admin'), 'results', 'result1'), { score: '6-0, 6-0' }));
    await assertSucceeds(getDoc(doc(db('admin'), 'results', 'result1')));
  });

  test('players outside the match cannot read the result', async () => {
    await assertFails(getDoc(doc(db('carol'), 'results', 'result1')));
    await assertSucceeds(getDoc(doc(db('alice'), 'results', 'result1')));
  });
});

describe('rankings and server-only collections', () => {
  test('approved members can read rankings; pending users cannot', async () => {
    await assertSucceeds(getDoc(doc(db('carol'), 'rankings', 'alice')));
    await assertFails(getDoc(doc(db('pending'), 'rankings', 'alice')));
  });

  test('nobody can write rankings from a client, not even an admin', async () => {
    await assertFails(updateDoc(doc(db('alice'), 'rankings', 'alice'), { position: 1 }));
    await assertFails(updateDoc(doc(db('admin'), 'rankings', 'bob'), { position: 1 }));
  });

  test('points and audit events are admin-read-only', async () => {
    await assertFails(getDoc(doc(db('alice'), 'playerPoints', 'alice')));
    await assertSucceeds(getDoc(doc(db('admin'), 'playerPoints', 'alice')));
    await assertFails(getDoc(doc(db('alice'), 'auditEvents', 'a1')));
    await assertSucceeds(getDoc(doc(db('admin'), 'auditEvents', 'a1')));
    await assertFails(setDoc(doc(db('admin'), 'auditEvents', 'a2'), { type: 'forged' }));
  });

  test('announcements are admin-read-only and never client-written', async () => {
    await env.withSecurityRulesDisabled((context) =>
      setDoc(doc(context.firestore(), 'announcements', 'x1'), { title: 'Hi' }));
    await assertSucceeds(getDoc(doc(db('admin'), 'announcements', 'x1')));
    await assertFails(getDoc(doc(db('alice'), 'announcements', 'x1')));
    await assertFails(setDoc(doc(db('admin'), 'announcements', 'x2'), { title: 'Forged' }));
  });

  test('signed-out visitors cannot read anything', async () => {
    await assertFails(getDoc(doc(db(null), 'rankings', 'alice')));
    await assertFails(getDoc(doc(db(null), 'players', 'alice')));
  });
});

describe('ranking history', () => {
  const entry = (uid) => doc(db(uid), 'players', 'alice', 'rankingHistory', 'h1');

  test('approved members can read ranking history; pending users cannot', async () => {
    await assertSucceeds(getDoc(entry('bob')));
    await assertFails(getDoc(entry('pending')));
    await assertFails(getDoc(entry(null)));
  });

  test('nobody can write ranking history from a client', async () => {
    await assertFails(updateDoc(entry('alice'), { position: 1 }));
    await assertFails(
      addDoc(collection(db('admin'), 'players', 'alice', 'rankingHistory'), {
        position: 1, reason: 'forged',
      }),
    );
  });
});

describe('notifications', () => {
  test('a user can read and mark their own notification as read', async () => {
    await assertSucceeds(getDoc(doc(db('alice'), 'notifications', 'n1')));
    await assertSucceeds(updateDoc(doc(db('alice'), 'notifications', 'n1'), { readAt: serverTimestamp() }));
  });

  test("a user cannot read or edit someone else's notification", async () => {
    await assertFails(getDoc(doc(db('bob'), 'notifications', 'n1')));
    await assertFails(updateDoc(doc(db('alice'), 'notifications', 'n1'), { title: 'Edited' }));
  });

  test('clients cannot create notifications', async () => {
    await assertFails(
      addDoc(collection(db('bob'), 'notifications'), { recipientId: 'alice', title: 'Spoof' }),
    );
  });
});

describe('push tokens', () => {
  const token = 'device-token-123';
  const tokenDoc = (uid, owner = uid) => doc(db(uid), 'users', owner, 'pushTokens', token);

  test('a user can register and remove their own device token', async () => {
    await assertSucceeds(
      setDoc(tokenDoc('alice'), { token, platform: 'android', updatedAt: serverTimestamp() }),
    );
    await assertSucceeds(deleteDoc(tokenDoc('alice')));
  });

  test("a user cannot register a token for someone else", async () => {
    await assertFails(
      setDoc(tokenDoc('bob', 'alice'), { token, platform: 'android', updatedAt: serverTimestamp() }),
    );
  });

  test('the document id must match the token and extra fields are refused', async () => {
    await assertFails(
      setDoc(tokenDoc('alice'), { token: 'other', platform: 'android', updatedAt: serverTimestamp() }),
    );
    await assertFails(
      setDoc(tokenDoc('alice'), {
        token, platform: 'android', updatedAt: serverTimestamp(), recipientId: 'bob',
      }),
    );
  });
});
