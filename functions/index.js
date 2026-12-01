const { initializeApp } = require('firebase-admin/app');
const { FieldValue, getFirestore } = require('firebase-admin/firestore');
const { HttpsError, onCall } = require('firebase-functions/v2/https');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const {
  onDocumentCreated,
  onDocumentUpdated,
} = require('firebase-functions/v2/firestore');
const { getMessaging } = require('firebase-admin/messaging');
const { callableOptions } = require('./app_check');
const {
  DisputeDecisionError,
  validateDisputeDecision,
} = require('./dispute_resolution');
const { getAuth } = require('firebase-admin/auth');
const { getStorage } = require('firebase-admin/storage');
const {
  FORMER_PLAYER_NAME,
  OPEN_CHALLENGE_STATUSES,
  planAccountDeletion,
} = require('./account_deletion');

const {
  calculatePositionsAfterInsertion,
} = require('./initial_ladder_position_plan');
const { calculatePlayerPoints } = require('./player_points_plan');
const {
  isDuplicatePaymentReport,
  normalizeMtnMomoReference,
} = require('./membership_flow');
const {
  calculateMatchWinner,
  calculateNewRankings,
} = require('./ranking_engine');
const {
  calculateInactivityDrops,
} = require('./inactivity_plan');
const {
  ChallengeEligibilityError,
  validateChallengePlacement,
  validateResultSubmissionTime,
} = require('./challenge_eligibility');

const { buildPushMessage, tokensToRemove } = require('./push_delivery');
const {
  kampalaHour,
  planMatchReminders,
  reminderKindForKampalaHour,
  validateAnnouncement,
} = require('./reminder_plan');

initializeApp();
const CALLABLE_OPTIONS = callableOptions();
const firestore = getFirestore();

// Appends one entry to players/{playerId}/rankingHistory so players can see
// how their position changed over time. Server-only (clients cannot write).
function recordRankingHistory(transaction, playerId, entry) {
  const reference = firestore
    .collection('players')
    .doc(playerId)
    .collection('rankingHistory')
    .doc();
  transaction.create(reference, {
    position: entry.position,
    previousPosition: entry.previousPosition ?? null,
    reason: entry.reason,
    sourceId: entry.sourceId ?? null,
    effectiveAt: FieldValue.serverTimestamp(),
  });
}

function addAdminNotifications(transaction, adminSnapshot, notification) {
  if (adminSnapshot.empty) {
    throw new HttpsError(
      'failed-precondition',
      'No Ladder Admin account is configured to receive membership requests.',
    );
  }
  for (const adminDocument of adminSnapshot.docs) {
    const notificationReference = firestore
      .collection('notifications')
      .doc();
    transaction.create(notificationReference, {
      recipientId: adminDocument.id,
      ...notification,
      createdAt: FieldValue.serverTimestamp(),
    });
  }
}

exports.approvePlayerRegistration = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in as an Admin to continue.');
  }

  const { userId, initialPosition, paymentVerified } = request.data ?? {};
  if (
    typeof userId !== 'string' ||
    userId.length === 0 ||
    !Number.isInteger(initialPosition) ||
    paymentVerified !== true
  ) {
    throw new HttpsError(
      'invalid-argument',
      'A player ID, integer initial position, and Admin payment confirmation are required.',
    );
  }

  const adminReference = firestore.collection('users').doc(request.auth.uid);
  const userReference = firestore.collection('users').doc(userId);
  const playerReference = firestore.collection('players').doc(userId);
  const rankingsReference = firestore.collection('rankings');
  const ladderStateReference = firestore
    .collection('system')
    .doc('ladderState');
  const auditReference = firestore.collection('auditEvents').doc();
  let assignedPosition;

  await firestore.runTransaction(async (transaction) => {
    const [
      adminSnapshot,
      userSnapshot,
      playerSnapshot,
      ladderStateSnapshot,
      rankingsSnapshot,
    ] = await Promise.all([
      transaction.get(adminReference),
      transaction.get(userReference),
      transaction.get(playerReference),
      transaction.get(ladderStateReference),
      transaction.get(rankingsReference),
    ]);

    if (adminSnapshot.data()?.role !== 'admin') {
      throw new HttpsError(
        'permission-denied',
        'Only the Ladder Admin can approve registrations.',
      );
    }

    const userData = userSnapshot.data();
    const playerData = playerSnapshot.data();
    if (
      !userSnapshot.exists ||
      !playerSnapshot.exists ||
      userData?.role !== 'player' ||
      userData?.registrationStatus !== 'pending' ||
      userData?.joinRequestStatus !== 'paymentReported' ||
      userData?.paymentStatus !== 'reported' ||
      typeof userData?.paymentReference !== 'string' ||
      playerData?.userId !== userId ||
      playerData?.registrationStatus !== 'pending' ||
      playerData?.joinRequestStatus !== 'paymentReported' ||
      playerData?.paymentStatus !== 'reported' ||
      playerData?.active !== false
    ) {
      throw new HttpsError(
        'failed-precondition',
        'This player is not awaiting registration approval.',
      );
    }

    if (
      rankingsSnapshot.docs.some((document) => {
        const data = document.data();
        return (
          document.id === userId ||
          data.playerId === userId ||
          data.player?.id === userId
        );
      })
    ) {
      throw new HttpsError(
        'already-exists',
        'This player already has a ladder position.',
      );
    }

    const currentPositions = {};
    for (const document of rankingsSnapshot.docs) {
      const position = document.data().position;
      if (!Number.isInteger(position)) {
        throw new HttpsError(
          'failed-precondition',
          'The existing ladder has invalid positions. Reconcile it before '
            + 'approving a player.',
        );
      }
      currentPositions[document.id] = position;
    }

    let plannedPositions;
    try {
      plannedPositions = calculatePositionsAfterInsertion(
        currentPositions,
        userId,
        initialPosition,
      );
    } catch (error) {
      const code =
        error instanceof RangeError ? 'invalid-argument' : 'failed-precondition';
      throw new HttpsError(code, error.message);
    }

    const ladderStateData = ladderStateSnapshot.data();
    const revision = ladderStateSnapshot.exists
      ? ladderStateData?.revision
      : 0;
    if (!Number.isInteger(revision) || revision < 0) {
      throw new HttpsError(
        'failed-precondition',
        'Ladder state is invalid. Ask an administrator to reconcile it.',
      );
    }

    for (const document of rankingsSnapshot.docs) {
      const nextPosition = plannedPositions[document.id];
      if (nextPosition !== document.data().position) {
        transaction.update(document.ref, { position: nextPosition });
        recordRankingHistory(transaction, rankingPlayerId(document), {
          position: nextPosition,
          previousPosition: document.data().position,
          reason: 'newPlayerPlaced',
          sourceId: userId,
        });
      }
    }

    assignedPosition = plannedPositions[userId];
    transaction.create(rankingsReference.doc(userId), {
      playerId: userId,
      position: assignedPosition,
      effectiveAt: FieldValue.serverTimestamp(),
      sourceResultId: null,
      version: 1,
    });
    recordRankingHistory(transaction, userId, {
      position: assignedPosition,
      reason: 'joined',
      sourceId: userId,
    });
    transaction.update(userReference, {
      registrationStatus: 'approved',
      joinRequestStatus: 'approved',
      paymentStatus: 'paid',
      approvedBy: request.auth.uid,
      approvedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.update(playerReference, {
      registrationStatus: 'approved',
      joinRequestStatus: 'approved',
      paymentStatus: 'paid',
      active: true,
      approvedBy: request.auth.uid,
      approvedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.create(auditReference, {
      actorId: request.auth.uid,
      actorRole: 'admin',
      eventType: 'registrationApproved',
      entityType: 'player',
      entityId: userId,
      before: {
        registrationStatus: 'pending',
        joinRequestStatus: 'paymentReported',
        paymentStatus: 'reported',
        paymentReference: userData.paymentReference,
      },
      after: {
        registrationStatus: 'approved',
        joinRequestStatus: 'approved',
        paymentStatus: 'paid',
        initialPosition: assignedPosition,
        membershipFeeUgx: 40000,
        shiftedPlayerIds: rankingsSnapshot.docs
          .filter(
            (document) =>
              plannedPositions[document.id] !== document.data().position,
          )
          .map((document) => document.id),
      },
      reason: 'Admin verified the membership payment.',
      createdAt: FieldValue.serverTimestamp(),
    });
    const playerNotificationReference = firestore
      .collection('notifications')
      .doc();
    transaction.create(playerNotificationReference, {
      recipientId: userId,
      title: 'Ladder membership approved',
      body: `Your UGX 40,000 payment is verified. You have joined the ladder at position ${assignedPosition}.`,
      createdAt: FieldValue.serverTimestamp(),
    });
    transaction.set(ladderStateReference, {
      revision: revision + 1,
      updatedAt: FieldValue.serverTimestamp(),
    });
  });

  return { approved: true, initialPosition: assignedPosition };
});

exports.requestToJoinLadder = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to request ladder membership.');
  }
  if (request.auth.token?.email_verified !== true) {
    throw new HttpsError(
      'failed-precondition',
      'Verify your email address before requesting to join the ladder. ' +
        'Open the link we emailed you, then try again.',
    );
  }

  const userId = request.auth.uid;
  const userReference = firestore.collection('users').doc(userId);
  const playerReference = firestore.collection('players').doc(userId);
  const adminQuery = firestore.collection('users').where('role', '==', 'admin');
  const auditReference = firestore.collection('auditEvents').doc();

  return firestore.runTransaction(async (transaction) => {
    const [userSnapshot, playerSnapshot, adminSnapshot] = await Promise.all([
      transaction.get(userReference),
      transaction.get(playerReference),
      transaction.get(adminQuery),
    ]);
    const userData = userSnapshot.data();
    const playerData = playerSnapshot.data();
    if (
      !userSnapshot.exists ||
      !playerSnapshot.exists ||
      userData?.role !== 'player' ||
      playerData?.userId !== userId ||
      playerData?.registrationStatus === 'approved' ||
      playerData?.active === true
    ) {
      throw new HttpsError(
        'failed-precondition',
        'A valid player profile is required to request membership.',
      );
    }

    if (userData.registrationStatus === 'approved') {
      throw new HttpsError(
        'failed-precondition',
        'This account has already joined the ladder.',
      );
    }
    if (
      userData.joinRequestStatus === 'requested' ||
      userData.joinRequestStatus === 'paymentReported'
    ) {
      return { requested: true, duplicate: true };
    }
    if (
      userData.registrationStatus !== 'notRequested' &&
      userData.registrationStatus !== 'pending'
    ) {
      throw new HttpsError(
        'failed-precondition',
        'This account cannot request ladder membership right now.',
      );
    }

    transaction.update(userReference, {
      registrationStatus: 'pending',
      joinRequestStatus: 'requested',
      paymentStatus: 'pending',
      joinRequestedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.update(playerReference, {
      registrationStatus: 'pending',
      joinRequestStatus: 'requested',
      paymentStatus: 'pending',
      joinRequestedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    addAdminNotifications(transaction, adminSnapshot, {
      type: 'ladderJoinRequested',
      title: 'New ladder membership request',
      body: `${userData.displayName} (${userData.email}) wants to join the ladder. Review this player in the Admin workspace to approve their request. Membership fee: UGX 40,000.`,
      entityId: userId,
    });
    transaction.create(auditReference, {
      actorId: userId,
      actorRole: 'player',
      eventType: 'ladderJoinRequested',
      entityType: 'player',
      entityId: userId,
      before: {
        registrationStatus: userData.registrationStatus,
        joinRequestStatus: userData.joinRequestStatus ?? 'notRequested',
      },
      after: {
        registrationStatus: 'pending',
        joinRequestStatus: 'requested',
        paymentStatus: 'pending',
      },
      reason: 'Player requested to join the ladder.',
      createdAt: FieldValue.serverTimestamp(),
    });
    return { requested: true, duplicate: false };
  });
});

exports.reportLadderPayment = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to report your payment.');
  }

  let transactionReference;
  try {
    transactionReference = normalizeMtnMomoReference(
      request.data?.transactionReference,
    );
  } catch (error) {
    throw new HttpsError(
      'invalid-argument',
      error.message,
    );
  }

  const userId = request.auth.uid;
  const userReference = firestore.collection('users').doc(userId);
  const playerReference = firestore.collection('players').doc(userId);
  const adminQuery = firestore.collection('users').where('role', '==', 'admin');
  const auditReference = firestore.collection('auditEvents').doc();

  return firestore.runTransaction(async (transaction) => {
    const [userSnapshot, playerSnapshot, adminSnapshot] = await Promise.all([
      transaction.get(userReference),
      transaction.get(playerReference),
      transaction.get(adminQuery),
    ]);
    const userData = userSnapshot.data();
    const joinRequestPending =
      userData?.joinRequestStatus === 'requested' ||
      (userData?.joinRequestStatus == null &&
        userData?.registrationStatus === 'pending' &&
        userData?.paymentStatus === 'pending');
    if (
      !userSnapshot.exists ||
      !playerSnapshot.exists ||
      userData?.role !== 'player' ||
      userData?.registrationStatus !== 'pending' ||
      !joinRequestPending ||
      playerSnapshot.data()?.userId !== userId ||
      playerSnapshot.data()?.registrationStatus !== 'pending' ||
      playerSnapshot.data()?.paymentStatus !== 'pending'
    ) {
      if (isDuplicatePaymentReport(
        userData?.joinRequestStatus,
        userData?.paymentReference,
        transactionReference,
      )) {
        return { reported: true, duplicate: true };
      }
      throw new HttpsError(
        'failed-precondition',
        'Request to join the ladder before reporting payment.',
      );
    }

    transaction.update(userReference, {
      joinRequestStatus: 'paymentReported',
      paymentStatus: 'reported',
      paymentReference: transactionReference,
      paymentReportedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    transaction.update(playerReference, {
      joinRequestStatus: 'paymentReported',
      paymentStatus: 'reported',
      paymentReference: transactionReference,
      paymentReportedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
    addAdminNotifications(transaction, adminSnapshot, {
      type: 'ladderPaymentReported',
      title: 'Player reported a membership payment',
      body: `${userData.displayName} (${userData.email}) reports paying UGX 40,000. MTN MoMo reference: ${transactionReference}. Verify it before approval.`,
      entityId: userId,
    });
    transaction.create(auditReference, {
      actorId: userId,
      actorRole: 'player',
      eventType: 'ladderPaymentReported',
      entityType: 'player',
      entityId: userId,
      before: {
        joinRequestStatus: 'requested',
        paymentStatus: 'pending',
      },
      after: {
        joinRequestStatus: 'paymentReported',
        paymentStatus: 'reported',
        paymentReference: transactionReference,
      },
      reason: 'Player submitted an external MTN MoMo payment reference; Admin verification is required.',
      createdAt: FieldValue.serverTimestamp(),
    });
    return { reported: true, duplicate: false };
  });
});

exports.addPlayerPoints = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in as an Admin to continue.');
  }

  const { requestId, playerId, points, reason } = request.data ?? {};
  if (
    typeof requestId !== 'string' ||
    !/^[A-Za-z0-9_-]{20,128}$/.test(requestId) ||
    typeof playerId !== 'string' ||
    playerId.length === 0 ||
    !Number.isSafeInteger(points) ||
    points <= 0 ||
    typeof reason !== 'string' ||
    reason.trim().length === 0 ||
    reason.trim().length > 300
  ) {
    throw new HttpsError(
      'invalid-argument',
      'A player, positive whole-number points amount, reason (up to 300 '
        + 'characters), and valid request ID are required.',
    );
  }

  const adminReference = firestore.collection('users').doc(request.auth.uid);
  const playerReference = firestore.collection('players').doc(playerId);
  const pointsReference = firestore.collection('playerPoints').doc(playerId);
  const eventReference = firestore
    .collection('playerPointEvents')
    .doc(requestId);
  const auditReference = firestore.collection('auditEvents').doc();

  return firestore.runTransaction(async (transaction) => {
    const [
      adminSnapshot,
      playerSnapshot,
      pointsSnapshot,
      eventSnapshot,
    ] = await Promise.all([
      transaction.get(adminReference),
      transaction.get(playerReference),
      transaction.get(pointsReference),
      transaction.get(eventReference),
    ]);

    if (adminSnapshot.data()?.role !== 'admin') {
      throw new HttpsError(
        'permission-denied',
        'Only the Ladder Admin can award player points.',
      );
    }

    if (eventSnapshot.exists) {
      const event = eventSnapshot.data();
      if (
        event?.actorId !== request.auth.uid ||
        event?.playerId !== playerId ||
        event?.pointsAdded !== points ||
        event?.reason !== reason.trim()
      ) {
        throw new HttpsError(
          'already-exists',
          'This points request ID was already used for another adjustment.',
        );
      }
      return { totalPoints: event.totalPointsAfter, duplicate: true };
    }

    const playerData = playerSnapshot.data();
    if (
      !playerSnapshot.exists ||
      playerData?.registrationStatus === 'pending' ||
      playerData?.active === false
    ) {
      throw new HttpsError(
        'failed-precondition',
        'Points can only be added to an active, approved player.',
      );
    }

    const currentTotal = pointsSnapshot.exists
      ? pointsSnapshot.data()?.totalPoints
      : 0;
    let totalPoints;
    try {
      totalPoints = calculatePlayerPoints(currentTotal, points);
    } catch (error) {
      throw new HttpsError('failed-precondition', error.message);
    }

    const now = FieldValue.serverTimestamp();
    transaction.set(
      pointsReference,
      {
        playerId,
        totalPoints,
        updatedBy: request.auth.uid,
        updatedAt: now,
        ...(pointsSnapshot.exists
          ? {}
          : { createdAt: FieldValue.serverTimestamp() }),
      },
      { merge: true },
    );
    transaction.create(eventReference, {
      actorId: request.auth.uid,
      playerId,
      pointsAdded: points,
      totalPointsBefore: currentTotal,
      totalPointsAfter: totalPoints,
      reason: reason.trim(),
      createdAt: FieldValue.serverTimestamp(),
    });
    transaction.create(auditReference, {
      actorId: request.auth.uid,
      actorRole: 'admin',
      eventType: 'playerPointsAdded',
      entityType: 'player',
      entityId: playerId,
      before: { totalPoints: currentTotal },
      after: { totalPoints, pointsAdded: points },
      reason: reason.trim(),
      createdAt: FieldValue.serverTimestamp(),
    });
    return { totalPoints, duplicate: false };
  });
});

function rankingPlayerId(document) {
  const data = document.data() ?? {};
  return typeof data.playerId === 'string' && data.playerId.length > 0
    ? data.playerId
    : document.id;
}

function isApprovedUserProfile(data) {
  if (!data) {
    return false;
  }
  return data.registrationStatus === undefined ||
    data.registrationStatus === 'approved';
}

function toDateOrNull(value) {
  if (value == null) {
    return null;
  }
  if (typeof value.toDate === 'function') {
    return value.toDate();
  }
  if (value instanceof Date) {
    return value;
  }
  return null;
}

// Trusted challenge placement. Clients may not create challenge documents
// directly; this function re-checks the ladder rules against server time and
// the current rankings before writing.
exports.createChallenge = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to place a challenge.');
  }

  const { challengedId, type, proposedDate } = request.data ?? {};
  if (typeof challengedId !== 'string' || challengedId.trim().length === 0) {
    throw new HttpsError('invalid-argument', 'Choose a player to challenge.');
  }
  if (type !== 'normal' && type !== 'god') {
    throw new HttpsError('invalid-argument', 'Unknown challenge type.');
  }
  const proposed = new Date(proposedDate);
  if (typeof proposedDate !== 'string' || Number.isNaN(proposed.getTime())) {
    throw new HttpsError('invalid-argument', 'Choose a valid match date.');
  }

  const challengerId = request.auth.uid;
  const challengeReference = firestore.collection('challenges').doc();

  return firestore.runTransaction(async (transaction) => {
    const [userSnapshot, challengerSnapshot, rankingsSnapshot] =
      await Promise.all([
        transaction.get(firestore.collection('users').doc(challengerId)),
        transaction.get(firestore.collection('players').doc(challengerId)),
        transaction.get(firestore.collection('rankings')),
      ]);

    if (!isApprovedUserProfile(userSnapshot.data())) {
      throw new HttpsError(
        'permission-denied',
        'Only approved ladder members can place challenges.',
      );
    }

    const currentPositions = {};
    for (const doc of rankingsSnapshot.docs) {
      const position = doc.data().position;
      if (Number.isInteger(position)) {
        currentPositions[rankingPlayerId(doc)] = position;
      }
    }

    const requestedAt = new Date();
    let positions;
    try {
      positions = validateChallengePlacement({
        type,
        challengerId,
        challengedId,
        currentPositions,
        requestedAt,
        proposedDate: proposed,
        cooldownStartedAt: toDateOrNull(
          challengerSnapshot.data()?.cooldownStartedAt,
        ),
      });
    } catch (error) {
      if (error instanceof ChallengeEligibilityError) {
        throw new HttpsError('failed-precondition', error.message);
      }
      throw error;
    }

    transaction.create(challengeReference, {
      challengerId,
      challengedId,
      type,
      status: 'pending',
      createdAt: FieldValue.serverTimestamp(),
      proposedDate: proposed,
      challengerPosition: positions.challengerPosition,
      challengedPosition: positions.challengedPosition,
    });

    return { challengeId: challengeReference.id };
  });
});

// Trusted match result submission. Enforces participation, the accepted
// challenge state, the score format and the 8 p.m. match-day deadline using
// server time, then notifies the opponent to confirm.
exports.submitMatchResult = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to submit a result.');
  }
  const { challengeId, score } = request.data ?? {};
  if (typeof challengeId !== 'string' || challengeId.trim().length === 0) {
    throw new HttpsError('invalid-argument', 'A valid challenge ID is required.');
  }
  if (typeof score !== 'string' || score.trim().length === 0) {
    throw new HttpsError('invalid-argument', 'Enter the match score.');
  }
  const normalizedScore = score.trim();
  try {
    calculateMatchWinner(normalizedScore);
  } catch (error) {
    throw new HttpsError(
      'invalid-argument',
      'Use scores such as 6-4, 6-3 with a clear winner.',
    );
  }

  const submitterId = request.auth.uid;
  const challengeReference = firestore.collection('challenges').doc(challengeId);
  const resultReference = firestore.collection('results').doc();
  const notificationReference = firestore.collection('notifications').doc();

  return firestore.runTransaction(async (transaction) => {
    const challengeSnapshot = await transaction.get(challengeReference);
    if (!challengeSnapshot.exists) {
      throw new HttpsError('not-found', 'Challenge was not found.');
    }
    const challenge = challengeSnapshot.data();
    if (
      submitterId !== challenge.challengerId &&
      submitterId !== challenge.challengedId
    ) {
      throw new HttpsError(
        'permission-denied',
        'Only a challenge participant can submit a result.',
      );
    }
    if (challenge.status !== 'accepted') {
      throw new HttpsError(
        'failed-precondition',
        'Results can only be submitted for accepted challenges.',
      );
    }
    if (challenge.resultId) {
      throw new HttpsError(
        'already-exists',
        'A result has already been submitted for this challenge.',
      );
    }
    const matchDate = toDateOrNull(challenge.proposedDate);
    if (matchDate) {
      try {
        validateResultSubmissionTime({ matchDate, submittedAt: new Date() });
      } catch (error) {
        if (error instanceof ChallengeEligibilityError) {
          throw new HttpsError('failed-precondition', error.message);
        }
        throw error;
      }
    }

    const opponentId = submitterId === challenge.challengerId
      ? challenge.challengedId
      : challenge.challengerId;

    transaction.create(resultReference, {
      challengeId,
      submittedBy: submitterId,
      score: normalizedScore,
      status: 'submitted',
      submittedAt: FieldValue.serverTimestamp(),
    });
    transaction.update(challengeReference, {
      resultId: resultReference.id,
      resultSubmittedAt: FieldValue.serverTimestamp(),
    });
    transaction.create(notificationReference, {
      recipientId: opponentId,
      type: 'matchResultSubmitted',
      title: 'Confirm match result',
      body: `Your opponent submitted ${normalizedScore}. Confirm or dispute it in Challenges.`,
      entityId: resultReference.id,
      createdAt: FieldValue.serverTimestamp(),
    });

    return { resultId: resultReference.id };
  });
});

// Applies a decided match result inside a transaction: winner from the
// score (challenger first), trusted ranking update, ranking history, winner
// cooldown, result and challenge status, ladder revision, notifications and
// audit. Shared by player confirmation and Admin dispute resolution.
function applyMatchOutcome(transaction, {
  resultId,
  resultReference,
  resultData,
  challengeReference,
  challengeData,
  rankingsSnapshot,
  ladderStateReference,
  ladderStateSnapshot,
  auditReference,
  reviewerId,
  score,
  actorRole,
  eventType,
  beforeStatus,
  auditReason,
  notifications,
  extraResultFields = {},
}) {
  let winner;
  try {
    winner = calculateMatchWinner(score);
  } catch (error) {
    throw new HttpsError('invalid-argument', error.message);
  }

  const rankingDocsByPlayerId = new Map();
  const currentPositions = {};
  for (const doc of rankingsSnapshot.docs) {
    const position = doc.data().position;
    if (!Number.isInteger(position)) {
      throw new HttpsError(
        'failed-precondition',
        'The ladder has invalid positions. Reconcile it before confirming.',
      );
    }
    const playerId = rankingPlayerId(doc);
    if (currentPositions[playerId] !== undefined) {
      throw new HttpsError(
        'failed-precondition',
        'Duplicate ranking entries were found. Reconcile the ladder first.',
      );
    }
    currentPositions[playerId] = position;
    rankingDocsByPlayerId.set(playerId, doc);
  }

  if (
    !rankingDocsByPlayerId.has(challengeData.challengerId) ||
    !rankingDocsByPlayerId.has(challengeData.challengedId)
  ) {
    throw new HttpsError(
      'failed-precondition',
      'Both match participants must have ladder ranking entries.',
    );
  }

  let newPositions;
  try {
    newPositions = calculateNewRankings({
      currentPositions,
      challengerId: challengeData.challengerId,
      challengedId: challengeData.challengedId,
      challengeType: challengeData.type,
      winner,
    });
  } catch (error) {
    throw new HttpsError('failed-precondition', error.message);
  }

  const winnerId =
    winner === 'challenger'
      ? challengeData.challengerId
      : challengeData.challengedId;
  const beforePositions = {
    [challengeData.challengerId]:
      currentPositions[challengeData.challengerId],
    [challengeData.challengedId]:
      currentPositions[challengeData.challengedId],
  };
  const afterPositions = {
    [challengeData.challengerId]: newPositions[challengeData.challengerId],
    [challengeData.challengedId]: newPositions[challengeData.challengedId],
  };

  for (const [playerId, nextPos] of Object.entries(newPositions)) {
    const doc = rankingDocsByPlayerId.get(playerId);
    if (!doc) {
      continue;
    }
    const previous = doc.data();
    if (nextPos === previous.position) {
      continue;
    }
    transaction.update(doc.ref, {
      position: nextPos,
      previousPosition: previous.position,
      effectiveAt: FieldValue.serverTimestamp(),
      sourceResultId: resultId,
      version: (Number.isInteger(previous.version) ? previous.version : 0) + 1,
    });
    recordRankingHistory(transaction, playerId, {
      position: nextPos,
      previousPosition: previous.position,
      reason: 'match',
      sourceId: resultId,
    });
  }

  const challengerPlayerReference = firestore
    .collection('players')
    .doc(challengeData.challengerId);
  const challengedPlayerReference = firestore
    .collection('players')
    .doc(challengeData.challengedId);

  transaction.update(challengerPlayerReference, {
    lastChallengeAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    ...(winnerId === challengeData.challengerId
      ? { cooldownStartedAt: FieldValue.serverTimestamp() }
      : {}),
  });
  transaction.update(challengedPlayerReference, {
    lastChallengeAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    ...(winnerId === challengeData.challengedId
      ? { cooldownStartedAt: FieldValue.serverTimestamp() }
      : {}),
  });

  const revision = ladderStateSnapshot.exists
    ? ladderStateSnapshot.data()?.revision ?? 0
    : 0;
  if (!Number.isInteger(revision) || revision < 0) {
    throw new HttpsError(
      'failed-precondition',
      'Ladder state is invalid. Ask an administrator to reconcile it.',
    );
  }

  transaction.update(resultReference, {
    status: 'confirmed',
    score,
    winnerSide: winner,
    winnerId,
    reviewedBy: reviewerId,
    reviewedAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
    ...extraResultFields,
  });
  transaction.update(challengeReference, {
    status: 'completed',
    completedAt: FieldValue.serverTimestamp(),
    updatedAt: FieldValue.serverTimestamp(),
  });
  transaction.set(
    ladderStateReference,
    {
      revision: revision + 1,
      updatedAt: FieldValue.serverTimestamp(),
    },
    { merge: true },
  );

  for (const notification of notifications({ winnerId })) {
    transaction.create(firestore.collection('notifications').doc(), {
      ...notification,
      entityId: resultId,
      createdAt: FieldValue.serverTimestamp(),
    });
  }

  transaction.create(auditReference, {
    actorId: reviewerId,
    actorRole,
    eventType,
    entityType: 'result',
    entityId: resultId,
    before: {
      status: beforeStatus,
      score: resultData.score,
      positions: beforePositions,
    },
    after: {
      status: 'confirmed',
      winner,
      winnerId,
      score,
      challengeId: resultData.challengeId,
      positions: afterPositions,
      cooldownStartedFor: winnerId,
    },
    reason: auditReason,
    createdAt: FieldValue.serverTimestamp(),
  });

  return {
    confirmed: true,
    duplicate: false,
    winner,
    winnerId,
    positions: afterPositions,
  };
}

exports.confirmMatchResult = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to confirm match result.');
  }

  const { resultId } = request.data ?? {};
  if (typeof resultId !== 'string' || resultId.trim().length === 0) {
    throw new HttpsError('invalid-argument', 'A valid result ID is required.');
  }

  const reviewerId = request.auth.uid;
  const resultReference = firestore.collection('results').doc(resultId);
  const auditReference = firestore.collection('auditEvents').doc();

  return firestore.runTransaction(async (transaction) => {
    const resultSnapshot = await transaction.get(resultReference);
    if (!resultSnapshot.exists) {
      throw new HttpsError('not-found', 'Match result document not found.');
    }
    const resultData = resultSnapshot.data();
    if (resultData.status !== 'submitted') {
      if (resultData.status === 'confirmed') {
        return {
          confirmed: true,
          duplicate: true,
          winner: resultData.winnerSide ?? null,
        };
      }
      throw new HttpsError(
        'failed-precondition',
        'Only submitted match results can be confirmed.',
      );
    }

    const challengeReference = firestore
      .collection('challenges')
      .doc(resultData.challengeId);
    const rankingsReference = firestore.collection('rankings');
    const ladderStateReference = firestore
      .collection('system')
      .doc('ladderState');

    const [challengeSnapshot, rankingsSnapshot, ladderStateSnapshot] =
      await Promise.all([
        transaction.get(challengeReference),
        transaction.get(rankingsReference),
        transaction.get(ladderStateReference),
      ]);

    if (!challengeSnapshot.exists) {
      throw new HttpsError('not-found', 'Associated challenge not found.');
    }
    const challengeData = challengeSnapshot.data();
    if (challengeData.status !== 'accepted') {
      throw new HttpsError(
        'failed-precondition',
        'Only accepted challenges can have confirmed results.',
      );
    }
    if (
      reviewerId !== challengeData.challengerId &&
      reviewerId !== challengeData.challengedId
    ) {
      throw new HttpsError(
        'permission-denied',
        'Only match participants can confirm the result.',
      );
    }
    if (reviewerId === resultData.submittedBy) {
      throw new HttpsError(
        'permission-denied',
        'The opponent must confirm the submitted score.',
      );
    }

    return applyMatchOutcome(transaction, {
      resultId,
      resultReference,
      resultData,
      challengeReference,
      challengeData,
      rankingsSnapshot,
      ladderStateReference,
      ladderStateSnapshot,
      auditReference,
      reviewerId,
      score: resultData.score,
      actorRole: 'player',
      eventType: 'matchResultConfirmed',
      beforeStatus: 'submitted',
      auditReason:
        'Opponent confirmed the match result; trusted ranking update applied.',
      notifications: () => [
        {
          recipientId: resultData.submittedBy,
          type: 'matchResultConfirmed',
          title: 'Result confirmed',
          body: 'Your opponent confirmed the match score. The ladder has been updated.',
        },
        {
          recipientId: reviewerId,
          type: 'matchResultConfirmed',
          title: 'Result recorded',
          body: 'You confirmed the match score. The ladder has been updated.',
        },
      ],
    });
  });
});

exports.applyInactivityDrops = onSchedule(
  {
    schedule: 'every day 00:15',
    timeZone: 'Africa/Kampala',
  },
  async () => {
    const ladderStateReference = firestore
      .collection('system')
      .doc('ladderState');
    const auditReference = firestore.collection('auditEvents').doc();

    await firestore.runTransaction(async (transaction) => {
      const [rankingsSnapshot, playersSnapshot, ladderStateSnapshot] =
        await Promise.all([
          transaction.get(firestore.collection('rankings')),
          transaction.get(firestore.collection('players')),
          transaction.get(ladderStateReference),
        ]);

      const playersById = new Map();
      for (const doc of playersSnapshot.docs) {
        playersById.set(doc.id, doc.data());
      }

      const rankingDocsByPlayerId = new Map();
      const currentPositions = {};
      const lastChallengeAtByPlayerId = {};
      for (const doc of rankingsSnapshot.docs) {
        const position = doc.data().position;
        if (!Number.isInteger(position)) {
          throw new Error('Invalid ranking positions during inactivity job.');
        }
        const playerId = rankingPlayerId(doc);
        currentPositions[playerId] = position;
        rankingDocsByPlayerId.set(playerId, doc);
        const player = playersById.get(playerId);
        if (player?.active === false) {
          continue;
        }
        const stamp = player?.lastChallengeAt ?? player?.lastActivityAt ?? null;
        if (stamp && typeof stamp.toDate === 'function') {
          lastChallengeAtByPlayerId[playerId] = stamp.toDate();
        } else if (stamp instanceof Date) {
          lastChallengeAtByPlayerId[playerId] = stamp;
        }
      }

      const asOf = new Date();
      const planned = calculateInactivityDrops({
        currentPositions,
        lastChallengeAtByPlayerId,
        asOf,
      });

      if (Object.keys(planned.changedPlayerIds).length === 0) {
        return;
      }

      for (const [playerId, nextPos] of Object.entries(planned.positions)) {
        const doc = rankingDocsByPlayerId.get(playerId);
        if (!doc || nextPos === doc.data().position) {
          continue;
        }
        const previous = doc.data();
        transaction.update(doc.ref, {
          position: nextPos,
          previousPosition: previous.position,
          effectiveAt: FieldValue.serverTimestamp(),
          sourceResultId: null,
          version: (Number.isInteger(previous.version) ? previous.version : 0) + 1,
        });
        recordRankingHistory(transaction, playerId, {
          position: nextPos,
          previousPosition: previous.position,
          reason: 'inactivity',
        });
      }

      const revision = ladderStateSnapshot.exists
        ? ladderStateSnapshot.data()?.revision ?? 0
        : 0;
      transaction.set(
        ladderStateReference,
        {
          revision: revision + 1,
          updatedAt: FieldValue.serverTimestamp(),
          lastInactivityRunAt: FieldValue.serverTimestamp(),
        },
        { merge: true },
      );
      transaction.create(auditReference, {
        actorId: 'system',
        actorRole: 'system',
        eventType: 'inactivityDropsApplied',
        entityType: 'ladder',
        entityId: 'rankings',
        before: { positions: currentPositions },
        after: {
          positions: planned.positions,
          changedPlayerIds: planned.changedPlayerIds,
        },
        reason:
          'Provisional Rule 10 job: one position drop per seven inactive days.',
        createdAt: FieldValue.serverTimestamp(),
      });
    });
  },
);

// Delivers every in-app notification as a push notification to the
// recipient's registered devices, and removes tokens FCM reports as dead.
// Push is best-effort: the in-app notification list is the source of truth.
exports.deliverPushNotification = onDocumentCreated(
  'notifications/{notificationId}',
  async (event) => {
    const notification = event.data?.data();
    const recipientId = notification?.recipientId;
    if (typeof recipientId !== 'string' || recipientId.length === 0) {
      return;
    }
    const tokensReference = firestore
      .collection('users')
      .doc(recipientId)
      .collection('pushTokens');
    const tokenSnapshot = await tokensReference.get();
    const tokens = tokenSnapshot.docs.map((doc) => doc.data().token ?? doc.id);
    const message = buildPushMessage(notification, tokens);
    if (!message) {
      return;
    }
    const response = await getMessaging().sendEachForMulticast(message);
    const stale = tokensToRemove(message.tokens, response.responses);
    await Promise.all(
      stale.map((token) => tokensReference.doc(token).delete()),
    );
  },
);

// --- Match reminders (ADR-016) ---------------------------------------------

async function sendMatchReminders(kind) {
  const now = new Date();
  const [challengeSnapshot, playerSnapshot] = await Promise.all([
    firestore.collection('challenges').where('status', '==', 'accepted').get(),
    firestore.collection('players').get(),
  ]);
  const namesById = {};
  for (const doc of playerSnapshot.docs) {
    const data = doc.data();
    if (typeof data.displayName === 'string') {
      namesById[doc.id] = data.displayName;
      if (typeof data.userId === 'string') namesById[data.userId] = data.displayName;
    }
  }
  const challenges = challengeSnapshot.docs.map((doc) => {
    const data = doc.data();
    return {
      id: doc.id,
      challengerId: data.challengerId,
      challengedId: data.challengedId,
      status: data.status,
      proposedDate: toDateOrNull(data.proposedDate),
      resultId: data.resultId ?? null,
    };
  });
  const planned = planMatchReminders({ kind, now, challenges, namesById });
  let sent = 0;
  for (const reminder of planned) {
    try {
      // create() fails if the reminder already exists, so retries are safe.
      await firestore.collection('notifications').doc(reminder.id).create({
        recipientId: reminder.recipientId,
        type: reminder.type,
        title: reminder.title,
        body: reminder.body,
        entityId: reminder.challengeId,
        createdAt: FieldValue.serverTimestamp(),
      });
      sent++;
    } catch (error) {
      if (error.code !== 6) throw error; // 6 = ALREADY_EXISTS
    }
  }
  console.log(`Match reminders (${kind}): ${sent} sent, ${planned.length - sent} already sent.`);
  return { planned: planned.length, sent };
}

// One Cloud Scheduler job (three free jobs per billing account) that runs
// at 07:00, 17:00 and 18:00 Kampala time and picks the reminder by hour.
exports.sendMatchReminders = onSchedule(
  { schedule: '0 7,17,18 * * *', timeZone: 'Africa/Kampala' },
  async () => {
    const kind = reminderKindForKampalaHour(kampalaHour(new Date()));
    if (!kind) {
      console.log('No reminder is scheduled for this hour.');
      return;
    }
    await sendMatchReminders(kind);
  },
);

// --- Admin announcements -----------------------------------------------------

exports.sendAnnouncement = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to send announcements.');
  }
  const adminId = request.auth.uid;
  const adminSnapshot = await firestore.collection('users').doc(adminId).get();
  if (adminSnapshot.data()?.role !== 'admin') {
    throw new HttpsError('permission-denied', 'Only the Ladder Admin can send announcements.');
  }
  let announcement;
  try {
    announcement = validateAnnouncement(request.data);
  } catch (error) {
    throw new HttpsError('invalid-argument', error.message);
  }

  const usersSnapshot = await firestore.collection('users').get();
  const recipients = usersSnapshot.docs
    .filter((doc) => isApprovedUserProfile(doc.data()) && doc.data().status !== 'inactive')
    .map((doc) => doc.id);

  const announcementReference = firestore.collection('announcements').doc();
  // Batches hold at most 500 writes; leave room for the two summary writes.
  const chunkSize = 400;
  for (let start = 0; start < recipients.length; start += chunkSize) {
    const batch = firestore.batch();
    for (const recipientId of recipients.slice(start, start + chunkSize)) {
      batch.create(firestore.collection('notifications').doc(), {
        recipientId,
        type: 'announcement',
        title: announcement.title,
        body: announcement.body,
        entityId: announcementReference.id,
        createdAt: FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  const summary = firestore.batch();
  summary.create(announcementReference, {
    ...announcement,
    sentBy: adminId,
    recipientCount: recipients.length,
    createdAt: FieldValue.serverTimestamp(),
  });
  summary.create(firestore.collection('auditEvents').doc(), {
    actorId: adminId,
    actorRole: 'admin',
    eventType: 'announcementSent',
    entityType: 'announcement',
    entityId: announcementReference.id,
    before: null,
    after: { title: announcement.title, recipientCount: recipients.length },
    reason: 'Admin announcement to members.',
    createdAt: FieldValue.serverTimestamp(),
  });
  await summary.commit();

  return { announcementId: announcementReference.id, recipientCount: recipients.length };
});

// --- Self-service account deletion (ADR-020) ---------------------------------

async function deleteInChunks(references) {
  for (let start = 0; start < references.length; start += 400) {
    const batch = firestore.batch();
    for (const reference of references.slice(start, start + 400)) batch.delete(reference);
    await batch.commit();
  }
}

exports.deleteMyAccount = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to delete your account.');
  }
  const uid = request.auth.uid;
  const userReference = firestore.collection('users').doc(uid);
  const playerReference = firestore.collection('players').doc(uid);

  const [userSnapshot, playerSnapshot, rankingSnapshot, asChallenger, asChallenged, admins] =
    await Promise.all([
      userReference.get(),
      playerReference.get(),
      firestore.collection('rankings').doc(uid).get(),
      firestore.collection('challenges').where('challengerId', '==', uid).get(),
      firestore.collection('challenges').where('challengedId', '==', uid).get(),
      firestore.collection('users').where('role', '==', 'admin').get(),
    ]);
  const openChallengeCount = [...asChallenger.docs, ...asChallenged.docs]
    .filter((doc) => OPEN_CHALLENGE_STATUSES.includes(doc.data().status)).length;
  const rankingPosition = rankingSnapshot.exists ? rankingSnapshot.data().position : null;

  const plan = planAccountDeletion({
    user: userSnapshot.data(),
    rankingPosition,
    openChallengeCount,
    adminCount: admins.size,
  });
  if (!plan.allowed) {
    throw new HttpsError('failed-precondition', plan.reason);
  }

  // Personal data: device tokens, own notifications, profile photo.
  const [tokens, notifications] = await Promise.all([
    userReference.collection('pushTokens').get(),
    firestore.collection('notifications').where('recipientId', '==', uid).get(),
  ]);
  await deleteInChunks([...tokens.docs, ...notifications.docs].map((doc) => doc.ref));
  try {
    await getStorage().bucket().deleteFiles({ prefix: `profilePhotos/${uid}/` });
  } catch (error) {
    console.warn(`Profile photo cleanup skipped for ${uid}: ${error.message}`);
  }

  const batch = firestore.batch();
  batch.delete(userReference);
  if (plan.keepAnonymisedPlayer && playerSnapshot.exists) {
    batch.set(playerReference, {
      userId: uid,
      displayName: FORMER_PLAYER_NAME,
      active: false,
      accountDeleted: true,
      deletedAt: FieldValue.serverTimestamp(),
      updatedAt: FieldValue.serverTimestamp(),
    });
  } else if (playerSnapshot.exists) {
    batch.delete(playerReference);
  }
  if (plan.notifyAdmins) {
    for (const admin of admins.docs) {
      batch.create(firestore.collection('notifications').doc(), {
        recipientId: admin.id,
        type: 'playerAccountDeleted',
        title: 'A ranked player deleted their account',
        body:
          `The player at position ${rankingPosition} deleted their account. ` +
          'Their position is unchanged and shown as "Former player" until you ' +
          'decide what the rules require.',
        entityId: uid,
        createdAt: FieldValue.serverTimestamp(),
      });
    }
  }
  batch.create(firestore.collection('auditEvents').doc(), {
    actorId: uid,
    actorRole: userSnapshot.data()?.role ?? 'player',
    eventType: 'accountDeleted',
    entityType: 'user',
    entityId: uid,
    before: { rankingPosition },
    after: { anonymisedPlayerKept: plan.keepAnonymisedPlayer },
    reason: 'User deleted their own account from the app.',
    createdAt: FieldValue.serverTimestamp(),
  });
  await batch.commit();

  await getAuth().deleteUser(uid);
  return { deleted: true, rankingPositionKept: plan.keepAnonymisedPlayer };
});

// --- Disputes (ADR-023) -------------------------------------------------------

// Tells every Admin when a player disputes a submitted score.
exports.notifyAdminsOfDispute = onDocumentUpdated('results/{resultId}', async (event) => {
  const before = event.data?.before.data();
  const after = event.data?.after.data();
  if (!before || !after || before.status === 'disputed' || after.status !== 'disputed') {
    return;
  }
  const admins = await firestore.collection('users').where('role', '==', 'admin').get();
  const batch = firestore.batch();
  for (const admin of admins.docs) {
    batch.create(firestore.collection('notifications').doc(), {
      recipientId: admin.id,
      type: 'matchResultDisputed',
      title: 'A match score was disputed',
      body: `Score ${after.score} needs your decision in the Admin workspace.`,
      entityId: event.params.resultId,
      createdAt: FieldValue.serverTimestamp(),
    });
  }
  await batch.commit();
});

// The Admin settles a disputed result: uphold or correct the score (the
// normal trusted ranking update then applies), or void the match (no
// ranking change). A written reason is required and audited.
exports.resolveDisputedResult = onCall(CALLABLE_OPTIONS, async (request) => {
  if (!request.auth) {
    throw new HttpsError('unauthenticated', 'Sign in to resolve disputes.');
  }
  const adminId = request.auth.uid;
  const adminSnapshot = await firestore.collection('users').doc(adminId).get();
  if (adminSnapshot.data()?.role !== 'admin') {
    throw new HttpsError('permission-denied', 'Only the Ladder Admin can resolve disputes.');
  }
  const { resultId } = request.data ?? {};
  if (typeof resultId !== 'string' || resultId.trim().length === 0) {
    throw new HttpsError('invalid-argument', 'A valid result ID is required.');
  }
  let decision;
  try {
    decision = validateDisputeDecision(request.data);
  } catch (error) {
    if (error instanceof DisputeDecisionError) {
      throw new HttpsError('invalid-argument', error.message);
    }
    throw error;
  }

  const resultReference = firestore.collection('results').doc(resultId);
  const auditReference = firestore.collection('auditEvents').doc();
  const ladderStateReference = firestore.collection('system').doc('ladderState');

  return firestore.runTransaction(async (transaction) => {
    const resultSnapshot = await transaction.get(resultReference);
    if (!resultSnapshot.exists) {
      throw new HttpsError('not-found', 'Match result not found.');
    }
    const resultData = resultSnapshot.data();
    if (resultData.status !== 'disputed') {
      throw new HttpsError('failed-precondition', 'Only disputed results can be resolved.');
    }
    const challengeReference = firestore.collection('challenges').doc(resultData.challengeId);
    const [challengeSnapshot, rankingsSnapshot, ladderStateSnapshot] = await Promise.all([
      transaction.get(challengeReference),
      transaction.get(firestore.collection('rankings')),
      transaction.get(ladderStateReference),
    ]);
    if (!challengeSnapshot.exists) {
      throw new HttpsError('not-found', 'Associated challenge not found.');
    }
    const challengeData = challengeSnapshot.data();
    if (challengeData.status !== 'accepted') {
      throw new HttpsError('failed-precondition', 'The challenge for this result is already closed.');
    }
    const players = [challengeData.challengerId, challengeData.challengedId];
    const resolution = {
      decision: decision.decision,
      reason: decision.reason,
      resolvedBy: adminId,
      resolvedAt: FieldValue.serverTimestamp(),
    };

    if (decision.decision === 'void') {
      transaction.update(resultReference, {
        status: 'voided',
        resolution,
        reviewedBy: adminId,
        reviewedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      transaction.update(challengeReference, {
        status: 'completed',
        resultVoided: true,
        completedAt: FieldValue.serverTimestamp(),
        updatedAt: FieldValue.serverTimestamp(),
      });
      for (const recipientId of players) {
        transaction.create(firestore.collection('notifications').doc(), {
          recipientId,
          type: 'matchResultVoided',
          title: 'Disputed match voided',
          body: `The Admin voided the disputed match. Rankings are unchanged. Reason: ${decision.reason}`,
          entityId: resultId,
          createdAt: FieldValue.serverTimestamp(),
        });
      }
      transaction.create(auditReference, {
        actorId: adminId,
        actorRole: 'admin',
        eventType: 'disputeResolvedVoid',
        entityType: 'result',
        entityId: resultId,
        before: { status: 'disputed', score: resultData.score },
        after: { status: 'voided', challengeId: resultData.challengeId },
        reason: decision.reason,
        createdAt: FieldValue.serverTimestamp(),
      });
      return { resolved: true, decision: 'void' };
    }

    const score = decision.correctedScore ?? resultData.score;
    const outcome = applyMatchOutcome(transaction, {
      resultId,
      resultReference,
      resultData,
      challengeReference,
      challengeData,
      rankingsSnapshot,
      ladderStateReference,
      ladderStateSnapshot,
      auditReference,
      reviewerId: adminId,
      score,
      actorRole: 'admin',
      eventType: decision.decision === 'correct' ? 'disputeResolvedCorrected' : 'disputeResolvedUpheld',
      beforeStatus: 'disputed',
      auditReason: decision.reason,
      notifications: () => players.map((recipientId) => ({
        recipientId,
        type: 'matchResultResolved',
        title: 'Dispute resolved',
        body:
          (decision.decision === 'correct'
            ? `The Admin corrected the score to ${score}.`
            : `The Admin upheld the score ${score}.`) +
          ` The ladder has been updated. Reason: ${decision.reason}`,
      })),
      extraResultFields: {
        resolution,
        ...(decision.decision === 'correct' ? { originalScore: resultData.score } : {}),
      },
    });
    return { resolved: true, decision: decision.decision, ...outcome };
  });
});
