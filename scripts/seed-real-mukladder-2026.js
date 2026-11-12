/**
 * Seed real tournament data from the 13th MUK LADDER 2026 Season
 * (Week 10 Day 3 - November 11, 2026).
 *
 * Populates:
 *   1. All 25 official tournament players with real standings, stats, phones, and emails.
 *   2. Dedicated Admin, Treasurer, and Player (Tugume Keith) accounts.
 *   3. A demo 'pending' player with reported MTN MoMo payment for live approval.
 *   4. Historical match scores from the email thread (Scores 2 through 22).
 *   5. Current active and scheduled fixtures.
 *
 * Prerequisites:
 *   firebase emulators:start --project mukladder-4351c
 *
 * Run:
 *   node scripts/seed-real-mukladder-2026.js
 */

process.env.FIRESTORE_EMULATOR_HOST =
  process.env.FIRESTORE_EMULATOR_HOST || '127.0.0.1:8080';
process.env.FIREBASE_AUTH_EMULATOR_HOST =
  process.env.FIREBASE_AUTH_EMULATOR_HOST || '127.0.0.1:9099';

const { createRequire } = require('node:module');
const path = require('node:path');
const requireFromFunctions = createRequire(
  path.join(__dirname, '..', 'functions', 'package.json'),
);

const { initializeApp } = requireFromFunctions('firebase-admin/app');
const { getAuth } = requireFromFunctions('firebase-admin/auth');
const { FieldValue, getFirestore, Timestamp } = requireFromFunctions(
  'firebase-admin/firestore',
);

const projectId = 'mukladder-4351c';

initializeApp({ projectId });
const auth = getAuth();
const db = getFirestore();

// 25 Players as of Week 10 Day 3
const realPlayers = [
  {
    name: 'Tayebwa Louis',
    email: 'tlruta@gmail.com',
    position: 1,
    originalPosition: 3,
    matchesWon: 2,
    matchesLost: 0,
    totalMatches: 2,
    phone: '0752755898',
    role: 'player',
  },
  {
    name: 'Wanale Fredrick',
    email: 'fwanale@gmail.com',
    position: 2,
    originalPosition: 2,
    matchesWon: 2,
    matchesLost: 1,
    totalMatches: 3,
    phone: '0703499656',
    role: 'player',
  },
  {
    name: 'Horeb Rukiri',
    email: 'horebrukiri@gmail.com',
    position: 3,
    originalPosition: 7,
    matchesWon: 2,
    matchesLost: 1,
    totalMatches: 3,
    phone: '0775542716',
    role: 'player',
  },
  {
    name: 'Tugume Keith',
    email: 'tugumekeith022@gmail.com',
    position: 4,
    originalPosition: 24,
    matchesWon: 2,
    matchesLost: 1,
    totalMatches: 3,
    phone: '0752331549',
    role: 'player',
  },
  {
    name: 'Ahimbisibwe Kevin',
    email: 'ahimbisibwekevin@gmail.com',
    position: 5,
    originalPosition: 11,
    matchesWon: 2,
    matchesLost: 1,
    totalMatches: 3,
    phone: '0768090194',
    role: 'player',
  },
  {
    name: 'Akolamazima Timothy',
    email: 'timyjima@gmail.com',
    position: 6,
    originalPosition: 4,
    matchesWon: 1,
    matchesLost: 3,
    totalMatches: 4,
    phone: '0779786135',
    role: 'player',
  },
  {
    name: 'Lwanga David',
    email: 'davidlwangat@gmail.com',
    position: 7,
    originalPosition: 20,
    matchesWon: 2,
    matchesLost: 1,
    totalMatches: 3,
    phone: '0779690420',
    role: 'player',
  },
  {
    name: 'Edrine Sennungi',
    email: 'edrinessennungi@gmail.com',
    position: 8,
    originalPosition: 23,
    matchesWon: 1,
    matchesLost: 2,
    totalMatches: 3,
    phone: '0708961597',
    role: 'player',
  },
  {
    name: 'Sembatya Ivan',
    email: 'sembatya2011@gmail.com',
    position: 9,
    originalPosition: 21,
    matchesWon: 2,
    matchesLost: 1,
    totalMatches: 3,
    phone: '0779656835',
    role: 'player',
  },
  {
    name: 'Matsiko Bob Ethan',
    email: 'bobmatsiko33@gmail.com',
    position: 10,
    originalPosition: 12,
    matchesWon: 2,
    matchesLost: 1,
    totalMatches: 3,
    phone: '0789255287',
    role: 'player',
  },
  {
    name: 'Andrew Lutwama',
    email: 'gudnuuz@gmail.com',
    position: 11,
    originalPosition: 1,
    matchesWon: 0,
    matchesLost: 1,
    totalMatches: 1,
    phone: '0701347704',
    role: 'player',
  },
  {
    name: 'Ageimo Paul',
    email: 'paul2ageimo@gmail.com',
    position: 12,
    originalPosition: 5,
    matchesWon: 0,
    matchesLost: 0,
    totalMatches: 0,
    phone: '0788074840',
    role: 'player',
  },
  {
    name: 'Kitandwe Emmanuel',
    email: 'emmanuelkitandwe@gmail.com',
    position: 13,
    originalPosition: 6,
    matchesWon: 0,
    matchesLost: 1,
    totalMatches: 1,
    phone: '0786505892',
    role: 'player',
  },
  {
    name: 'Oryada Andrew Jackson',
    email: '1234oryada@gmail.com',
    position: 14,
    originalPosition: 8,
    matchesWon: 0,
    matchesLost: 0,
    totalMatches: 0,
    phone: '0772428950',
    role: 'player',
  },
  {
    name: 'Ambrose Agumenaitwe',
    email: 'ambroseagumenaitwe@mukladder.test',
    position: 15,
    originalPosition: 9,
    matchesWon: 0,
    matchesLost: 0,
    totalMatches: 0,
    phone: '0703868487',
    role: 'player',
  },
  {
    name: 'Kalega William',
    email: 'kalegawilliam@gmail.com',
    position: 16,
    originalPosition: 10,
    matchesWon: 0,
    matchesLost: 0,
    totalMatches: 0,
    phone: '0772898130',
    role: 'player',
  },
  {
    name: 'Kaweewo Francis',
    email: 'fkaweewo1@gmail.com',
    position: 17,
    originalPosition: 13,
    matchesWon: 0,
    matchesLost: 1,
    totalMatches: 1,
    phone: '0701402385',
    role: 'player',
  },
  {
    name: 'Kibirige Dean',
    email: 'kibirigedean@yahoo.com',
    position: 18,
    originalPosition: 17,
    matchesWon: 2,
    matchesLost: 1,
    totalMatches: 3,
    phone: '0780791344',
    role: 'admin',
  },
  {
    name: 'Wambuza John',
    email: 'johnwambi232@gmail.com',
    position: 19,
    originalPosition: 16,
    matchesWon: 1,
    matchesLost: 1,
    totalMatches: 2,
    phone: '0767320287',
    role: 'player',
  },
  {
    name: 'Mugenyi Kevin',
    email: 'kevoir1@yahoo.com',
    position: 20,
    originalPosition: 14,
    matchesWon: 0,
    matchesLost: 0,
    totalMatches: 0,
    phone: '0750799733',
    role: 'player',
  },
  {
    name: 'Mpomba Matthew',
    email: 'mpombamatthew@mukladder.test',
    position: 21,
    originalPosition: 15,
    matchesWon: 0,
    matchesLost: 0,
    totalMatches: 0,
    phone: '0756773097',
    role: 'player',
  },
  {
    name: 'Dr. Aldar Borisov',
    email: 'dr_borissov@yahoo.com',
    position: 22,
    originalPosition: 22,
    matchesWon: 1,
    matchesLost: 4,
    totalMatches: 5,
    phone: '0702853363',
    role: 'player',
  },
  {
    name: 'Kalungi Carey Gingo',
    email: 'careay@yahoo.co.uk',
    position: 23,
    originalPosition: 18,
    matchesWon: 0,
    matchesLost: 0,
    totalMatches: 0,
    phone: '0752524564',
    role: 'player',
  },
  {
    name: 'Kutesakwe Andrew',
    email: 'andrewkutesa@yahoo.com',
    position: 24,
    originalPosition: 19,
    matchesWon: 0,
    matchesLost: 1,
    totalMatches: 1,
    phone: '0772660111',
    role: 'player',
  },
  {
    name: 'Prince Rutenta',
    email: 'princerutenta@mukladder.test',
    position: 25,
    originalPosition: 25,
    matchesWon: 0,
    matchesLost: 0,
    totalMatches: 0,
    phone: '0786657385',
    role: 'player',
  },
];

// Additional demo accounts
const additionalAccounts = [
  {
    name: 'Ladder Admin (Demo)',
    email: 'admin@mukladder.test',
    role: 'admin',
    position: null,
    phone: '0780791344',
    registrationStatus: 'approved',
    joinRequestStatus: 'approved',
    paymentStatus: 'paid',
  },
  {
    name: 'Sarah Namakula (Treasurer)',
    email: 'treasurer@mukladder.test',
    role: 'treasurer',
    position: null,
    phone: '0772123456',
    registrationStatus: 'approved',
    joinRequestStatus: 'approved',
    paymentStatus: 'paid',
  },
  {
    name: 'Ceaser Yiga (Pending Applicant)',
    email: 'pending@mukladder.test',
    role: 'player',
    position: null,
    phone: '0759000111',
    registrationStatus: 'pending',
    joinRequestStatus: 'requested',
    paymentStatus: 'pending',
    paymentReference: 'MTN-UG-9842103',
  },
];

const playerUidMap = new Map();

async function upsertAuthAndFirestoreUser(u) {
  let userRecord;
  const password = u.role === 'admin' ? 'admin123' : u.role === 'treasurer' ? 'treasurer123' : 'player123';
  try {
    userRecord = await auth.createUser({
      email: u.email,
      password: password,
      displayName: u.name,
    });
  } catch (error) {
    if (error.code !== 'auth/email-already-exists') {
      throw error;
    }
    userRecord = await auth.getUserByEmail(u.email);
  }

  const uid = userRecord.uid;
  playerUidMap.set(u.name, uid);

  const isApproved = u.registrationStatus ? u.registrationStatus === 'approved' : true;
  const joinStatus = u.joinRequestStatus || (isApproved ? 'approved' : 'requested');
  const payStatus = u.paymentStatus || (isApproved ? 'paid' : 'pending');

  await db.collection('users').doc(uid).set({
    uid,
    email: u.email,
    displayName: u.name,
    phone: u.phone || null,
    role: u.role || 'player',
    status: 'active',
    registrationStatus: isApproved ? 'approved' : 'pending',
    joinRequestStatus: joinStatus,
    paymentStatus: payStatus,
    paymentReference: u.paymentReference || null,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    lastActivityAt: FieldValue.serverTimestamp(),
  }, { merge: true });

  await db.collection('players').doc(uid).set({
    userId: uid,
    displayName: u.name,
    phone: u.phone || null,
    registrationStatus: isApproved ? 'approved' : 'pending',
    joinRequestStatus: joinStatus,
    paymentStatus: payStatus,
    active: isApproved,
    originalPosition: u.originalPosition || null,
    matchesWon: u.matchesWon || 0,
    matchesLost: u.matchesLost || 0,
    totalMatches: u.totalMatches || 0,
    createdAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  }, { merge: true });

  if (isApproved && Number.isInteger(u.position)) {
    await db.collection('rankings').doc(uid).set({
      playerId: uid,
      position: u.position,
      effectiveAt: FieldValue.serverTimestamp(),
      sourceResultId: null,
      version: 1,
    });
  }

  return uid;
}

// Historical matches from the email thread
const matchHistory = [
  { challenger: 'Matsiko Bob Ethan', challenged: 'Wanale Fredrick', score: '6-2, 6-2', type: 'god', winner: 'Matsiko Bob Ethan', note: 'Score 2 (G.O.D.)' },
  { challenger: 'Ahimbisibwe Kevin', challenged: 'Andrew Lutwama', score: 'WO', type: 'god', winner: 'Ahimbisibwe Kevin', note: 'Score 3 (Kevin becomes #1)' },
  { challenger: 'Matsiko Bob Ethan', challenged: 'Akolamazima Timothy', score: '6-4, 6-4', type: 'normal', winner: 'Matsiko Bob Ethan', note: 'Score 4' },
  { challenger: 'Sembatya Ivan', challenged: 'Dr. Aldar Borisov', score: '6-1, 6-1', type: 'normal', winner: 'Sembatya Ivan', note: 'Score 5' },
  { challenger: 'Sembatya Ivan', challenged: 'Akolamazima Timothy', score: '6-1, 6-3', type: 'normal', winner: 'Sembatya Ivan', note: 'Score 6' },
  { challenger: 'Edrine Sennungi', challenged: 'Dr. Aldar Borisov', score: '6-4, 3-6, 7-5', type: 'normal', winner: 'Edrine Sennungi', note: 'Score 7' },
  { challenger: 'Lwanga David', challenged: 'Dr. Aldar Borisov', score: '6-1, 6-2', type: 'normal', winner: 'Lwanga David', note: 'Score 8' },
  { challenger: 'Tayebwa Louis', challenged: 'Sembatya Ivan', score: '5-7, 6-2, 6-3', type: 'normal', winner: 'Tayebwa Louis', note: 'Score 9' },
  { challenger: 'Akolamazima Timothy', challenged: 'Edrine Sennungi', score: '6-3, 6-0', type: 'normal', winner: 'Akolamazima Timothy', note: 'Score 10' },
  { challenger: 'Dr. Aldar Borisov', challenged: 'Tugume Keith', score: '6-1, 6-2', type: 'normal', winner: 'Dr. Aldar Borisov', note: 'Score 11' },
  { challenger: 'Kibirige Dean', challenged: 'Dr. Aldar Borisov', score: '6-0, 6-2', type: 'normal', winner: 'Kibirige Dean', note: 'Score 12' },
  { challenger: 'Tayebwa Louis', challenged: 'Ahimbisibwe Kevin', score: '6-0, 6-1', type: 'normal', winner: 'Tayebwa Louis', note: 'Score 13 (Louis dethrones Kevin)' },
  { challenger: 'Wanale Fredrick', challenged: 'Kaweewo Francis', score: '7-6, 6-2', type: 'normal', winner: 'Wanale Fredrick', note: 'Score 14' },
  { challenger: 'Tugume Keith', challenged: 'Kutesakwe Andrew', score: 'WO', type: 'normal', winner: 'Tugume Keith', note: 'Score 15' },
  { challenger: 'Lwanga David', challenged: 'Edrine Sennungi', score: '6-3, 6-2', type: 'normal', winner: 'Lwanga David', note: 'Score 16' },
  { challenger: 'Horeb Rukiri', challenged: 'Kitandwe Emmanuel', score: 'WO', type: 'normal', winner: 'Horeb Rukiri', note: 'Score 17' },
  { challenger: 'Ahimbisibwe Kevin', challenged: 'Akolamazima Timothy', score: '7-5, 7-5', type: 'normal', winner: 'Ahimbisibwe Kevin', note: 'Score 18' },
  { challenger: 'Horeb Rukiri', challenged: 'Lwanga David', score: '6-3, 3-6, 6-1', type: 'normal', winner: 'Horeb Rukiri', note: 'Score 19' },
  { challenger: 'Wanale Fredrick', challenged: 'Horeb Rukiri', score: 'WO', type: 'normal', winner: 'Wanale Fredrick', note: 'Score 20' },
  { challenger: 'Tugume Keith', challenged: 'Matsiko Bob Ethan', score: 'WO', type: 'normal', winner: 'Tugume Keith', note: 'Score 21 (Keith climbs to #4)' },
  { challenger: 'Kibirige Dean', challenged: 'Wambuza John', score: 'WO', type: 'normal', winner: 'Kibirige Dean', note: 'Score 22' },
];

async function seedMatches() {
  console.log('\nSeeding historical match results & challenges...');
  let i = 1;
  for (const m of matchHistory) {
    const challengerUid = playerUidMap.get(m.challenger);
    const challengedUid = playerUidMap.get(m.challenged);
    if (!challengerUid || !challengedUid) continue;

    const challengeId = `hist-chal-${i}`;
    const resultId = `hist-res-${i}`;

    await db.collection('challenges').doc(challengeId).set({
      id: challengeId,
      challengerId: challengerUid,
      challengedId: challengedUid,
      type: m.type,
      status: 'completed',
      createdAt: Timestamp.fromDate(new Date(Date.now() - (30 - i) * 86400000)),
      completedAt: Timestamp.fromDate(new Date(Date.now() - (29 - i) * 86400000)),
      note: m.note,
    });

    const winnerUid = playerUidMap.get(m.winner);
    await db.collection('results').doc(resultId).set({
      id: resultId,
      challengeId: challengeId,
      submittedBy: winnerUid,
      score: m.score,
      status: 'confirmed',
      submittedAt: Timestamp.fromDate(new Date(Date.now() - (29 - i) * 86400000)),
      reviewedBy: winnerUid === challengerUid ? challengedUid : challengerUid,
      reviewedAt: Timestamp.fromDate(new Date(Date.now() - (29 - i) * 86400000)),
    });
    i++;
  }

  // Active / Upcoming Fixtures from Week 10 Day 3 email:
  // 1. Sembatya Ivan (9) v Ahimbisibwe Kevin (5) - Friday 13/11/2026 @ 4pm MUK Courts
  const sembatyaUid = playerUidMap.get('Sembatya Ivan');
  const kevinUid = playerUidMap.get('Ahimbisibwe Kevin');
  if (sembatyaUid && kevinUid) {
    await db.collection('challenges').doc('fixture-sembatya-kevin').set({
      id: 'fixture-sembatya-kevin',
      challengerId: sembatyaUid,
      challengedId: kevinUid,
      type: 'normal',
      status: 'accepted',
      createdAt: FieldValue.serverTimestamp(),
      proposedDate: Timestamp.fromDate(new Date(2026, 10, 13, 16, 0)),
      note: 'Friday 13/11/2026 @ 4pm MUK Courts',
    });
  }

  // 2. Tugume Keith (4) v Horeb Rukiri (3) - Ready for live presentation challenge!
  const keithUid = playerUidMap.get('Tugume Keith');
  const rukiriUid = playerUidMap.get('Horeb Rukiri');
  console.log(`✓ Seeded ${i - 1} historical results and upcoming fixtures.`);
}

async function main() {
  console.log(`\n======================================================`);
  console.log(` Seeding 13th MUK LADDER 2026 Season into Emulator...`);
  console.log(`======================================================\n`);

  await db.collection('system').doc('ladderState').set(
    { revision: 10, updatedAt: FieldValue.serverTimestamp() },
    { merge: true },
  );

  console.log('Seeding 25 Tournament Players:');
  for (const p of realPlayers) {
    const uid = await upsertAuthAndFirestoreUser(p);
    console.log(`  [Pos ${String(p.position).padStart(2)}] ${p.name.padEnd(24)} (${p.email})`);
  }

  console.log('\nSeeding Dedicated Role Accounts:');
  for (const a of additionalAccounts) {
    const uid = await upsertAuthAndFirestoreUser(a);
    console.log(`  [${a.role.toUpperCase()}] ${a.name.padEnd(30)} (${a.email})`);
  }

  await seedMatches();

  console.log('\n======================================================');
  console.log(' SEEDING COMPLETE! Working Demo Accounts for Tonight:');
  console.log('======================================================');
  console.log('1. Ladder Admin:');
  console.log('   Email:    kibirigedean@yahoo.com (or admin@mukladder.test)');
  console.log('   Password: admin123');
  console.log('   Role:     Admin (can approve join requests, review scores, view audit)\n');
  console.log('2. Player (You - Keith Tugume, Ranked #4):');
  console.log('   Email:    tugumekeith022@gmail.com');
  console.log('   Password: player123');
  console.log('   Role:     Player (can challenge Louis #1, Wanale #2, Horeb #3)\n');
  console.log('3. Top Seed (Louis Tayebwa, Ranked #1):');
  console.log('   Email:    tlruta@gmail.com');
  console.log('   Password: player123\n');
  console.log('4. Pending Applicant (For Live Approval Demo):');
  console.log('   Email:    pending@mukladder.test');
  console.log('   Password: player123');
  console.log('   MoMo Ref: MTN-UG-9842103 (UGX 40,000 paid flag ready for Admin)');
  console.log('======================================================\n');
}

main().catch((error) => {
  console.error('❌ Seeding failed:', error);
  process.exit(1);
});
