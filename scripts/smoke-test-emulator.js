/**
 * End-to-end smoke test against the Firebase Emulator Suite.
 *
 * Prerequisites (fresh emulator):
 *   firebase emulators:start --project mukladder-4351c
 *   node scripts/create-test-users.js
 *
 * Run:
 *   node scripts/smoke-test-emulator.js
 *
 * Emulator-only: it signs in with the seeded test accounts and rewrites
 * ladder data. Never point it at a real Firebase project.
 */
// Emulator smoke test: challenge -> accept -> submit -> confirm -> rankings,
// plus the server-side rejections and Firestore rule denials.
process.env.FIRESTORE_EMULATOR_HOST = '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST = '127.0.0.1:9099';
const { createRequire } = require('node:module');
const req = createRequire(
  require('node:path').join(__dirname, '..', 'functions', 'package.json'),
);
const { initializeApp } = req('firebase-admin/app');
const { getFirestore, Timestamp } = req('firebase-admin/firestore');

const PROJECT = 'mukladder-4351c';
initializeApp({ projectId: PROJECT });
const db = getFirestore();

let passed = 0;
let failed = 0;
function check(name, ok, detail = '') {
  if (ok) passed++; else failed++;
  console.log(`${ok ? 'PASS' : 'FAIL'}  ${name}${detail ? `  (${detail})` : ''}`);
}

async function signIn(email, password = 'player123') {
  const r = await fetch(
    'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake',
    { method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }) },
  );
  const j = await r.json();
  if (!j.idToken) throw new Error(`sign-in failed for ${email}: ${JSON.stringify(j)}`);
  return { uid: j.localId, token: j.idToken };
}

async function call(user, name, data) {
  const r = await fetch(`http://127.0.0.1:5001/${PROJECT}/us-central1/${name}`, {
    method: 'POST',
    headers: { 'content-type': 'application/json', authorization: `Bearer ${user.token}` },
    body: JSON.stringify({ data }),
  });
  return r.json();
}

async function clientCreate(user, collection, fields) {
  const r = await fetch(
    `http://127.0.0.1:8080/v1/projects/${PROJECT}/databases/(default)/documents/${collection}`,
    { method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${user.token}` },
      body: JSON.stringify({ fields }) },
  );
  return r.status;
}

const DAY = 24 * 60 * 60 * 1000;
const kampalaMidnight = (offsetDays) => {
  const nowK = new Date(Date.now() + 3 * 3600 * 1000);
  const midK = Date.UTC(nowK.getUTCFullYear(), nowK.getUTCMonth(), nowK.getUTCDate());
  return new Date(midK - 3 * 3600 * 1000 + offsetDays * DAY);
};

async function positions() {
  const snap = await db.collection('rankings').get();
  const out = {};
  for (const d of snap.docs) out[d.data().playerId ?? d.id] = d.data();
  return out;
}

(async () => {
  const p1 = await signIn('player1@mukladder.test');
  const p2 = await signIn('player2@mukladder.test');
  const p4 = await signIn('player4@mukladder.test');
  const pending = await signIn('pending@mukladder.test');
  const before = await positions();
  console.log('Start positions:', [p1, p2, p4].map((u) => before[u.uid]?.position).join(', '),
    '(player1, player2, player4)');

  // --- Challenge placement --------------------------------------------------
  const tooSoon = await call(p4, 'createChallenge',
    { challengedId: p1.uid, type: 'normal', proposedDate: kampalaMidnight(0).toISOString() });
  check('rejects a match date of today', /next day/.test(tooSoon.error?.message ?? ''), tooSoon.error?.message);

  const below = await call(p2, 'createChallenge',
    { challengedId: p4.uid, type: 'normal', proposedDate: kampalaMidnight(1).toISOString() });
  check('rejects challenging a lower-ranked player', /ranked above/.test(below.error?.message ?? ''), below.error?.message);

  const notMember = await call(pending, 'createChallenge',
    { challengedId: p1.uid, type: 'normal', proposedDate: kampalaMidnight(1).toISOString() });
  check('rejects a pending (unapproved) player', notMember.error?.status === 'PERMISSION_DENIED', notMember.error?.message);

  const directChallenge = await clientCreate(p4, 'challenges', {
    challengerId: { stringValue: p4.uid }, challengedId: { stringValue: p1.uid },
    type: { stringValue: 'normal' }, status: { stringValue: 'pending' },
  });
  check('Firestore rules deny direct challenge creation', directChallenge === 403, `HTTP ${directChallenge}`);

  const created = await call(p4, 'createChallenge',
    { challengedId: p1.uid, type: 'normal', proposedDate: kampalaMidnight(1).toISOString() });
  const challengeId = created.result?.challengeId;
  check('player4 (#4) challenges player1 (#1) for tomorrow', !!challengeId, JSON.stringify(created.error ?? ''));
  if (!challengeId) throw new Error('cannot continue without a challenge');
  const stored = (await db.collection('challenges').doc(challengeId).get()).data();
  check('server stored positions and pending status',
    stored.status === 'pending' && stored.challengerPosition === 4 && stored.challengedPosition === 1);

  // Simulate: player1 accepted and match day has arrived.
  await db.collection('challenges').doc(challengeId).update({
    status: 'accepted', proposedDate: Timestamp.fromDate(kampalaMidnight(0)),
  });

  // --- Result submission ----------------------------------------------------
  const directResult = await clientCreate(p4, 'results', {
    challengeId: { stringValue: challengeId }, submittedBy: { stringValue: p4.uid },
    score: { stringValue: '6-4, 6-3' }, status: { stringValue: 'submitted' },
  });
  check('Firestore rules deny direct result creation', directResult === 403, `HTTP ${directResult}`);

  const badScore = await call(p4, 'submitMatchResult', { challengeId, score: '6-6' });
  check('rejects a score without a winner', badScore.error?.status === 'INVALID_ARGUMENT', badScore.error?.message);

  const submitted = await call(p4, 'submitMatchResult', { challengeId, score: '6-4, 6-3' });
  const resultId = submitted.result?.resultId;
  check('player4 submits 6-4, 6-3 on match day', !!resultId, JSON.stringify(submitted.error ?? ''));

  const twice = await call(p1, 'submitMatchResult', { challengeId, score: '3-6, 4-6' });
  check('rejects a second result for the same challenge', twice.error?.status === 'ALREADY_EXISTS', twice.error?.message);

  const notif = await db.collection('notifications')
    .where('recipientId', '==', p1.uid).where('entityId', '==', resultId).get();
  check('opponent gets a "Confirm match result" notification',
    notif.docs.some((d) => d.data().type === 'matchResultSubmitted'));

  // --- Confirmation and ranking change --------------------------------------
  const selfConfirm = await call(p4, 'confirmMatchResult', { resultId });
  check('submitter cannot confirm their own score', selfConfirm.error?.status === 'PERMISSION_DENIED', selfConfirm.error?.message);

  const confirmed = await call(p1, 'confirmMatchResult', { resultId });
  check('player1 confirms the result', confirmed.result?.confirmed === true, JSON.stringify(confirmed.error ?? confirmed.result));

  const after = await positions();
  console.log('End positions:  ', [p1, p2, p4].map((u) => after[u.uid]?.position).join(', '),
    '(player1, player2, player4)');
  check('winner moved up the ladder', after[p4.uid].position < before[p4.uid].position,
    `#${before[p4.uid].position} -> #${after[p4.uid].position}`);
  check('ranking records previousPosition', after[p4.uid].previousPosition === before[p4.uid].position);
  const winner = (await db.collection('players').doc(p4.uid).get()).data();
  check('winner cooldown stamped', !!winner.cooldownStartedAt);
  const history = await db.collection('players').doc(p4.uid)
    .collection('rankingHistory').where('sourceId', '==', resultId).get();
  check('ranking history records the move',
    history.docs.some((d) => d.data().reason === 'match'
      && d.data().position === after[p4.uid].position));

  const again = await call(p1, 'confirmMatchResult', { resultId });
  check('confirming twice is harmless', again.result?.duplicate === true, JSON.stringify(again.error ?? again.result));

  // --- Cooldown and deadline -----------------------------------------------
  const cooldown = await call(p4, 'createChallenge',
    { challengedId: p2.uid, type: 'god', proposedDate: kampalaMidnight(1).toISOString() });
  check('winner cannot challenge during the 2-day cooldown', /wait two days/.test(cooldown.error?.message ?? ''), cooldown.error?.message);

  const late = await db.collection('challenges').add({
    challengerId: p2.uid, challengedId: p1.uid, type: 'normal', status: 'accepted',
    createdAt: Timestamp.now(), proposedDate: Timestamp.fromDate(kampalaMidnight(-1)),
  });
  const lateResult = await call(p2, 'submitMatchResult', { challengeId: late.id, score: '6-1, 6-1' });
  check('rejects a result after match day', /before 8:00 p\.m\./.test(lateResult.error?.message ?? ''), lateResult.error?.message);

  // --- Announcements --------------------------------------------------------
  const admin = await signIn('admin@mukladder.test', 'admin123');
  const notAdmin = await call(p1, 'sendAnnouncement', { title: 'Hi', body: 'Spoof' });
  check('players cannot send announcements', notAdmin.error?.status === 'PERMISSION_DENIED', notAdmin.error?.message);
  const announced = await call(admin, 'sendAnnouncement',
    { title: 'Courts closed', body: 'No matches on Saturday.' });
  const announcementId = announced.result?.announcementId;
  check('Admin sends an announcement', !!announcementId && announced.result.recipientCount > 0,
    JSON.stringify(announced.error ?? announced.result));
  const received = await db.collection('notifications')
    .where('entityId', '==', announcementId ?? '-').get();
  const recipients = new Set(received.docs.map((d) => d.data().recipientId));
  check('approved players receive it; pending players do not',
    recipients.has(p1.uid) && recipients.has(p4.uid) && !recipients.has(pending.uid),
    `${recipients.size} recipients`);

  // --- Push tokens ----------------------------------------------------------
  const otherToken = await fetch(
    `http://127.0.0.1:8080/v1/projects/${PROJECT}/databases/(default)/documents/users/${p1.uid}/pushTokens?documentId=abc`,
    { method: 'POST',
      headers: { 'content-type': 'application/json', authorization: `Bearer ${p2.token}` },
      body: JSON.stringify({ fields: { token: { stringValue: 'abc' } } }) },
  );
  check("rules stop a user writing someone else's push token", otherToken.status === 403, `HTTP ${otherToken.status}`);

  // --- Email verification ---------------------------------------------------
  const signUp = await fetch(
    'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signUp?key=fake',
    { method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email: 'unverified@mukladder.test', password: 'player123', returnSecureToken: true }) },
  ).then((r) => r.json());
  const unverified = { uid: signUp.localId, token: signUp.idToken };
  await db.collection('users').doc(unverified.uid).set({
    uid: unverified.uid, email: 'unverified@mukladder.test', displayName: 'Unverified',
    role: 'player', status: 'active', registrationStatus: 'notRequested',
    joinRequestStatus: 'notRequested', paymentStatus: 'pending',
  });
  await db.collection('players').doc(unverified.uid).set({
    userId: unverified.uid, displayName: 'Unverified', active: false,
    registrationStatus: 'notRequested', joinRequestStatus: 'notRequested', paymentStatus: 'pending',
  });
  const unverifiedJoin = await call(unverified, 'requestToJoinLadder', {});
  check('an unverified email cannot request to join',
    /Verify your email/.test(unverifiedJoin.error?.message ?? ''), unverifiedJoin.error?.message);
  const { getAuth } = req('firebase-admin/auth');
  await getAuth().updateUser(unverified.uid, { emailVerified: true });
  const verifiedUser = await signIn('unverified@mukladder.test');
  const verifiedJoin = await call(verifiedUser, 'requestToJoinLadder', {});
  check('after verifying, the join request goes through',
    !verifiedJoin.error, JSON.stringify(verifiedJoin.error ?? verifiedJoin.result));

  // --- Account deletion -----------------------------------------------------
  const blocked = await call(p2, 'deleteMyAccount', {});
  check('deletion is blocked while challenges are open',
    /challenges in progress/.test(blocked.error?.message ?? ''), blocked.error?.message);

  const gone = await call(pending, 'deleteMyAccount', {});
  check('an unranked player can delete their account', gone.result?.deleted === true,
    JSON.stringify(gone.error ?? gone.result));
  const pendingProfile = await db.collection('users').doc(pending.uid).get();
  const pendingPlayer = await db.collection('players').doc(pending.uid).get();
  check('their profile and player record are removed', !pendingProfile.exists && !pendingPlayer.exists);
  let signInFails = false;
  try { await signIn('pending@mukladder.test'); } catch { signInFails = true; }
  check('their sign-in no longer works', signInFails);

  const p3 = await signIn('player3@mukladder.test');
  const p3Before = (await db.collection('rankings').doc(p3.uid).get()).data();
  const ranked = await call(p3, 'deleteMyAccount', {});
  check('a ranked player can delete their account', ranked.result?.rankingPositionKept === true,
    JSON.stringify(ranked.error ?? ranked.result));
  const p3Player = (await db.collection('players').doc(p3.uid).get()).data();
  const p3After = (await db.collection('rankings').doc(p3.uid).get()).data();
  check('their slot is anonymised and the position is unchanged',
    p3Player?.displayName === 'Former player' && !p3Player.photoUrl
      && p3After?.position === p3Before?.position);
  const adminNotice = await db.collection('notifications')
    .where('type', '==', 'playerAccountDeleted').where('entityId', '==', p3.uid).get();
  check('the Admin is told to decide on the position', !adminNotice.empty);

  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
