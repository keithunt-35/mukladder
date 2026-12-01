import '../../features/challenges/domain/challenge.dart';
import '../../features/players/domain/player.dart';
import '../../features/results/domain/match_result.dart';

/// Visual meaning of a status, independent of the exact colours used.
enum StatusTone { neutral, info, success, warning, danger }

/// A human-readable status label plus its tone.
class StatusLabel {
  const StatusLabel(this.text, this.tone);

  final String text;
  final StatusTone tone;
}

extension ChallengeTypeLabel on ChallengeType {
  String get label => switch (this) {
    ChallengeType.normal => 'Normal',
    ChallengeType.god => 'G.O.D.',
  };
}

/// Describes a challenge status from the viewer's perspective, so the label
/// says who needs to act next.
StatusLabel challengeStatusLabel(
  ChallengeStatus status, {
  required bool isIncoming,
}) {
  return switch (status) {
    ChallengeStatus.pending =>
      isIncoming
          ? const StatusLabel('Waiting for you', StatusTone.warning)
          : const StatusLabel('Awaiting reply', StatusTone.info),
    ChallengeStatus.alternativeDateProposed =>
      isIncoming
          ? const StatusLabel('New date proposed', StatusTone.info)
          : const StatusLabel('New date to review', StatusTone.warning),
    ChallengeStatus.accepted => const StatusLabel(
      'Accepted',
      StatusTone.success,
    ),
    ChallengeStatus.rejected => const StatusLabel(
      'Declined',
      StatusTone.neutral,
    ),
    ChallengeStatus.completed => const StatusLabel(
      'Completed',
      StatusTone.neutral,
    ),
    ChallengeStatus.expired => const StatusLabel('Expired', StatusTone.danger),
  };
}

/// Describes a result status from the viewer's perspective.
StatusLabel resultStatusLabel(
  ResultStatus status, {
  required bool submittedByViewer,
}) {
  return switch (status) {
    ResultStatus.submitted =>
      submittedByViewer
          ? const StatusLabel('Awaiting confirmation', StatusTone.info)
          : const StatusLabel('Confirm result', StatusTone.warning),
    ResultStatus.confirmed => const StatusLabel(
      'Confirmed',
      StatusTone.success,
    ),
    ResultStatus.disputed => const StatusLabel('Disputed', StatusTone.danger),
    ResultStatus.voided => const StatusLabel('Voided', StatusTone.neutral),
  };
}

StatusLabel paymentStatusLabel(PaymentStatus status) {
  return switch (status) {
    PaymentStatus.paid => const StatusLabel('Paid', StatusTone.success),
    PaymentStatus.pending => const StatusLabel('Pending', StatusTone.warning),
    PaymentStatus.overdue => const StatusLabel('Overdue', StatusTone.danger),
    PaymentStatus.unknown => const StatusLabel('Unknown', StatusTone.neutral),
  };
}

/// Confirmation message after the viewer responds to a challenge.
String challengeResponseMessage(ChallengeStatus response) {
  return switch (response) {
    ChallengeStatus.accepted => 'Challenge accepted.',
    ChallengeStatus.rejected => 'Challenge declined.',
    ChallengeStatus.alternativeDateProposed => 'New date proposed.',
    _ => 'Challenge updated.',
  };
}

/// Confirmation message after the viewer confirms or disputes a result.
String resultTransitionMessage(ResultStatus status) {
  return switch (status) {
    ResultStatus.confirmed => 'Result confirmed. Ladder rankings updated.',
    ResultStatus.disputed => 'Result disputed. An Admin will review it.',
    ResultStatus.submitted => 'Result submitted.',
    ResultStatus.voided => 'Match voided. Rankings are unchanged.',
  };
}
