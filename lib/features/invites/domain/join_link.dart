/// Deep link that opens MUKLadder's create-account screen.
///
/// Uses the app's own `mukladder://` scheme (declared in the Android
/// manifest), so it only works on phones that already have the app.
const joinLink = 'mukladder://app/join';

/// Router path the join link maps to.
const joinPath = '/join';

/// Text an Admin can share alongside the QR code.
const joinInviteText =
    'Join the MUK Tennis Ladder: install MUKLadder, then open $joinLink '
    'or scan the QR code shown by the Ladder Admin to create your account.';
