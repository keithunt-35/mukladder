/**
 * Emulator test for the Admin dispute workflow. Seeds its own matches, so
 * it does not depend on the 6 a.m.–8 p.m. challenge window.
 *
 *   firebase emulators:exec --project mukladder-4351c --only auth,firestore,functions \
 *     "node scripts/create-test-users.js && node scripts/smoke-test-disputes.js"
 *
 * Emulator-only. Never point it at a real Firebase project.
 */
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

async function signIn(email, password) {
  const r = await fetch(
    'http://127.0.0.1:9099/identitytoolkit.googleapis.com/v1/accounts:signInWithPassword?key=fake',
    { method: 'POST', headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ email, password, returnSecureToken: true }) },
  );
  const j = await r.json();
  if (!j.idToken) throw new Error(`sign-in failed for ${email}`);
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

// The opponent disputes through the Firestore REST API, as the app does.
async function dispute(user, resultId) {
  const url = `http://127.0.0.1:8080/v1/projects/${PROJECT}/databases/(default)/documents/results/${resultId}` +
    '?updateMask.fieldPaths=status&updateMask.fieldPaths=reviewedBy&updateMask.fieldPaths=reviewedAt' +
    '&updateMask.fieldPaths=updatedAt';
  const now = new Date().toISOString();
  const r = await fetch(url, {
    method: 'PATCH',
    headers: { 'content-type': 'application/json', authorization: `Bearer ${user.token}` },
    body: JSON.stringify({ fields: {
      status: { stringValue: 'disputed' },
      reviewedBy: { stringValue: user.uid },
      reviewedAt: { timestampValue: now },
      updatedAt: { timestampValue: now },
    } }),
  });
  return r.status;
}

async function position(uid) {
  return (await db.collection('rankings').doc(uid).get()).data()?.position;
}

async function seedMatch(challengerId, challengedId, score) {
  const challenge = await db.collection('challenges').add({
    challengerId, challengedId, type: 'normal', status: 'accepted',
    createdAt: Timestamp.now(), proposedDate: Timestamp.now(),
  });
  const result = await db.collection('results').add({
    challengeId: challenge.id, submittedBy: challengerId, score,
    status: 'submitted', submittedAt: Timestamp.now(),
  });
  await challenge.update({ resultId: result.id });
  return { challengeId: challenge.id, resultId: result.id };
}

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

(async () => {
  const admin = await signIn('admin@mukladder.test', 'admin123');
  const p1 = await signIn('player1@mukladder.test', 'player123');
  const p2 = await signIn('player2@mukladder.test', 'player123');
  const p3 = await signIn('player3@mukladder.test', 'player123');
  const p4 = await signIn('player4@mukladder.test', 'player123');

  // 1. Void: player4 (#4) claims a win over player3 (#3); player3 disputes.
  const voidMatch = await seedMatch(p4.uid, p3.uid, '6-4, 6-4');
  check('the opponent can dispute a submitted score', (await dispute(p3, voidMatch.resultId)) === 200);
  let alerted = false;
  for (let attempt = 0; attempt < 20 && !alerted; attempt++) {
    await sleep(500);
    const alert = await db.collection('notifications')
      .where('type', '==', 'matchResultDisputed').where('entityId', '==', voidMatch.resultId).get();
    alerted = alert.docs.some((d) => d.data().recipientId === admin.uid);
  }
  check('the Admin is alerted to the dispute', alerted);

  const notAdmin = await call(p1, 'resolveDisputedResult',
    { resultId: voidMatch.resultId, decision: 'void', reason: 'Trying my luck' });
  check('players cannot resolve disputes', notAdmin.error?.status === 'PERMISSION_DENIED', notAdmin.error?.message);
  const noReason = await call(admin, 'resolveDisputedResult',
    { resultId: voidMatch.resultId, decision: 'void', reason: '' });
  check('a reason is required', noReason.error?.status === 'INVALID_ARGUMENT', noReason.error?.message);

  const [p3Before, p4Before] = [await position(p3.uid), await position(p4.uid)];
  const voided = await call(admin, 'resolveDisputedResult',
    { resultId: voidMatch.resultId, decision: 'void', reason: 'Match was not completed' });
  check('the Admin voids the match', voided.result?.decision === 'void', JSON.stringify(voided.error ?? voided.result));
  const voidResult = (await db.collection('results').doc(voidMatch.resultId).get()).data();
  const voidChallenge = (await db.collection('challenges').doc(voidMatch.challengeId).get()).data();
  check('voiding changes no positions and closes the challenge',
    (await position(p3.uid)) === p3Before && (await position(p4.uid)) === p4Before
      && voidResult.status === 'voided' && voidChallenge.status === 'completed'
      && voidResult.resolution?.reason === 'Match was not completed');
  const again = await call(admin, 'resolveDisputedResult',
    { resultId: voidMatch.resultId, decision: 'uphold', reason: 'Second decision' });
  check('a resolved dispute cannot be decided twice', again.error?.status === 'FAILED_PRECONDITION', again.error?.message);

  // 2. Correct: player4 submitted a loss over player2 that was really a win.
  const correctMatch = await seedMatch(p4.uid, p2.uid, '3-6, 2-6');
  await dispute(p2, correctMatch.resultId);
  const badScore = await call(admin, 'resolveDisputedResult',
    { resultId: correctMatch.resultId, decision: 'correct', reason: 'Score sheet', correctedScore: '6-4, 4-6' });
  check('a corrected score must have a clear winner', badScore.error?.status === 'INVALID_ARGUMENT', badScore.error?.message);
  const p2Before = await position(p2.uid);
  const corrected = await call(admin, 'resolveDisputedResult',
    { resultId: correctMatch.resultId, decision: 'correct', reason: 'Score sheet signed by both', correctedScore: '6-3, 6-2' });
  check('the Admin corrects the score', corrected.result?.decision === 'correct', JSON.stringify(corrected.error ?? corrected.result));
  const correctedResult = (await db.collection('results').doc(correctMatch.resultId).get()).data();
  check('the corrected score is stored with the original',
    correctedResult.status === 'confirmed' && correctedResult.score === '6-3, 6-2'
      && correctedResult.originalScore === '3-6, 2-6' && correctedResult.winnerId === p4.uid);
  check('the ladder updates from the corrected score',
    (await position(p4.uid)) === p2Before, `#${p4Before} -> #${await position(p4.uid)}`);

  // 3. Uphold: player3 beat player1 and player1 disputes without grounds.
  const upholdMatch = await seedMatch(p3.uid, p1.uid, '6-1, 6-1');
  await dispute(p1, upholdMatch.resultId);
  const p1Before = await position(p1.uid);
  const upheld = await call(admin, 'resolveDisputedResult',
    { resultId: upholdMatch.resultId, decision: 'uphold', reason: 'Witnesses confirm the score' });
  check('the Admin upholds the score', upheld.result?.decision === 'uphold', JSON.stringify(upheld.error ?? upheld.result));
  check('the ladder updates from the upheld score', (await position(p3.uid)) === p1Before);
  const audit = await db.collection('auditEvents')
    .where('entityId', 'in', [voidMatch.resultId, correctMatch.resultId, upholdMatch.resultId]).get();
  const types = new Set(audit.docs.map((d) => d.data().eventType));
  check('every decision is audited with its reason',
    ['disputeResolvedVoid', 'disputeResolvedCorrected', 'disputeResolvedUpheld'].every((t) => types.has(t))
      && audit.docs.every((d) => d.data().actorRole === 'admin' && d.data().reason));
  const told = await db.collection('notifications')
    .where('entityId', '==', upholdMatch.resultId).where('type', '==', 'matchResultResolved').get();
  check('both players are told the decision', told.size === 2);

  // 4. Normal confirmation still works through the shared ranking code.
  const confirmMatch = await seedMatch(p2.uid, p1.uid, '6-2, 6-2');
  const [p1Now, p2Now] = [await position(p1.uid), await position(p2.uid)];
  const confirmed = await call(p1, 'confirmMatchResult', { resultId: confirmMatch.resultId });
  check('a player confirmation still updates the ladder',
    confirmed.result?.confirmed === true
      && (p2Now > p1Now ? (await position(p2.uid)) === p1Now : (await position(p2.uid)) === p2Now),
    JSON.stringify(confirmed.error ?? confirmed.result));
  const history = await db.collection('players').doc(p2.uid).collection('rankingHistory')
    .where('sourceId', '==', confirmMatch.resultId).get();
  check('ranking history is still recorded on confirmation', p2Now <= p1Now || !history.empty);

  console.log(`\n${passed} passed, ${failed} failed`);
  process.exit(failed ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
