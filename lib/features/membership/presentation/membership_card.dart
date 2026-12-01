import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/application/auth_providers.dart';
import '../../auth/domain/app_user.dart';
import '../application/membership_providers.dart';

class MembershipCard extends ConsumerStatefulWidget {
  const MembershipCard({required this.user, super.key});

  final AppUser user;

  @override
  ConsumerState<MembershipCard> createState() => _MembershipCardState();
}

class _MembershipCardState extends ConsumerState<MembershipCard> {
  final _paymentReferenceController = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _paymentReferenceController.dispose();
    super.dispose();
  }

  Future<void> _requestMembership() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(membershipApplicationRepositoryProvider)
          .requestToJoinLadder();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Membership request sent to the Admin.'),
          ),
        );
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        setState(() => _error = error.message ?? error.code);
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(() => _error = error.message ?? error.code);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _resendVerification() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(authServiceProvider).sendEmailVerification();
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Verification email sent. Check your inbox and spam.'),
        ),
      );
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => _error = error.message ?? error.code);
    } on StateError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _checkVerification() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    ref.invalidate(emailVerifiedProvider);
    try {
      final verified = await ref.read(emailVerifiedProvider.future);
      if (!verified && mounted) {
        setState(
          () => _error =
              'Your email is not verified yet. Open the link in the email, '
              'then try again.',
        );
      }
    } on FirebaseException catch (error) {
      if (mounted) setState(() => _error = error.message ?? error.code);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reportPayment() async {
    final reference = _paymentReferenceController.text.trim();
    if (!RegExp(r'^[A-Za-z0-9-]{4,80}$').hasMatch(reference)) {
      setState(() {
        _error = 'Enter a valid MTN MoMo transaction reference.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(membershipApplicationRepositoryProvider)
          .reportPayment(transactionReference: reference);
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        setState(() => _error = error.message ?? error.code);
      }
    } on FirebaseException catch (error) {
      if (mounted) {
        setState(() => _error = error.message ?? error.code);
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final requestStatus = widget.user.joinRequestStatus;
    // Unknown (loading or offline) counts as verified; the server checks too.
    final emailVerified = ref
        .watch(emailVerifiedProvider)
        .maybeWhen(data: (verified) => verified, orElse: () => true);
    final needsVerification = requestStatus == 'notRequested' && !emailVerified;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(
              requestStatus == 'paymentReported'
                  ? Icons.hourglass_top_rounded
                  : Icons.sports_tennis,
              size: 44,
            ),
            const SizedBox(height: 16),
            Text(
              switch (requestStatus) {
                'paymentReported' => 'Payment submitted for verification',
                'requested' => 'Complete your ladder membership',
                _ => 'Join the MUKLadder',
              },
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(switch (requestStatus) {
              'paymentReported' =>
                'Your payment reference '
                    '${widget.user.paymentReference ?? 'was submitted'} '
                    'has been sent to the Admin. They must verify the UGX '
                    '40,000 payment before approving your place in the ladder.',
              'requested' =>
                'Your request has been sent to the Admin. The annual ladder '
                    'fee is UGX 40,000. After paying using official instructions, '
                    'submit the MTN MoMo transaction reference below.',
              _ =>
                'Request to join the ladder and pay the annual membership fee '
                    'of UGX 40,000.',
            }, textAlign: TextAlign.center),
            if (requestStatus == 'notRequested') ...[
              const SizedBox(height: 12),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'MTN MoMo in-app payment is not configured yet. Tap Join '
                    'Ladder to notify the Admin, then get the official payment '
                    'instructions from them before sending money. The app will '
                    'not charge you.',
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
            if (requestStatus == 'requested') ...[
              const SizedBox(height: 20),
              TextField(
                controller: _paymentReferenceController,
                enabled: !_busy,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'MTN MoMo transaction reference',
                  helperText: 'Submit only after you have paid UGX 40,000.',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _busy ? null : _reportPayment,
                icon: const Icon(Icons.receipt_long_outlined),
                label: Text(
                  _busy ? 'Submitting...' : 'I’ve paid — submit reference',
                ),
              ),
            ] else if (needsVerification) ...[
              const SizedBox(height: 20),
              Card(
                color: Theme.of(context).colorScheme.secondaryContainer,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.mark_email_unread_outlined),
                        title: Text('Verify your email to join'),
                        subtitle: Text(
                          'We sent a link to your email address. Open it, '
                          'then come back and tap I’ve verified.',
                        ),
                      ),
                      Wrap(
                        alignment: WrapAlignment.end,
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: _busy ? null : _resendVerification,
                            child: const Text('Resend email'),
                          ),
                          FilledButton(
                            onPressed: _busy ? null : _checkVerification,
                            child: const Text('I’ve verified'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ] else if (requestStatus == 'notRequested') ...[
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _busy ? null : _requestMembership,
                icon: const Icon(Icons.group_add_outlined),
                label: Text(_busy ? 'Sending request...' : 'Join Ladder'),
              ),
            ] else if (requestStatus == 'paymentReported') ...[
              const SizedBox(height: 20),
              const Card(
                child: ListTile(
                  leading: Icon(Icons.hourglass_top_rounded),
                  title: Text('Awaiting Admin verification'),
                  subtitle: Text(
                    'You will be admitted to the ladder after the Admin '
                    'verifies your payment.',
                  ),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
