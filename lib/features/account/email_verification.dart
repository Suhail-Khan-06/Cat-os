import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../sync/sync_controller.dart';
import 'auth_service.dart';

/// Wait after a successful send before another one is allowed.
const int kVerifyCooldownSeconds = 60;

/// Longer wait after the server says there were too many requests.
const int kVerifyBackoffSeconds = 300;

@immutable
class EmailVerificationState {
  const EmailVerificationState({
    this.uid,
    this.sending = false,
    this.checking = false,
    this.sent = false,
    this.verified = false,
    this.secondsLeft = 0,
    this.error,
  });

  /// The account this state describes.
  final String? uid;
  final bool sending;
  final bool checking;
  final bool sent;
  final bool verified;

  /// Seconds until another email may be requested.
  final int secondsLeft;
  final String? error;

  EmailVerificationState copyWith({
    bool? sending,
    bool? checking,
    bool? sent,
    bool? verified,
    int? secondsLeft,
    String? error,
    bool clearError = false,
  }) =>
      EmailVerificationState(
        uid: uid,
        sending: sending ?? this.sending,
        checking: checking ?? this.checking,
        sent: sent ?? this.sent,
        verified: verified ?? this.verified,
        secondsLeft: secondsLeft ?? this.secondsLeft,
        error: clearError ? null : (error ?? this.error),
      );
}

final emailVerificationProvider =
    NotifierProvider<EmailVerificationController, EmailVerificationState>(
  EmailVerificationController.new,
);

/// Sending and checking the verification email. Lives outside the widgets so
/// the cooldown survives leaving and reopening the Account screen.
class EmailVerificationController extends Notifier<EmailVerificationState> {
  Timer? _timer;

  @override
  EmailVerificationState build() {
    ref.onDispose(() => _timer?.cancel());
    return const EmailVerificationState();
  }

  /// Starts afresh when a different account is signed in.
  String? _bind() {
    final uid = ref.read(authServiceProvider).currentUser?.uid;
    if (uid != state.uid) {
      _timer?.cancel();
      state = EmailVerificationState(uid: uid);
    }
    return uid;
  }

  /// Does nothing while a send is running or during the cooldown. Failures are
  /// reported in the state, never thrown.
  Future<void> send() async {
    final uid = _bind();
    if (uid == null || state.sending || state.secondsLeft > 0) return;
    state = state.copyWith(sending: true, clearError: true);
    try {
      await ref.read(authServiceProvider).sendEmailVerification();
      if (state.uid != uid) return;
      state = state.copyWith(sending: false, sent: true);
      _cooldown(kVerifyCooldownSeconds);
    } on AuthFailure catch (e) {
      if (state.uid != uid) return;
      state = state.copyWith(sending: false, error: e.message);
      if (e.code == 'too-many-requests') _cooldown(kVerifyBackoffSeconds);
    } catch (_) {
      if (state.uid != uid) return;
      state = state.copyWith(
          sending: false, error: 'Could not send the email. Please try again.');
    }
  }

  /// Asks the server whether the address is verified now. [quiet] checks
  /// (screen opened, app resumed) report nothing when it is not.
  Future<void> check({bool quiet = false}) async {
    final uid = _bind();
    if (uid == null || state.checking) return;
    state = state.copyWith(checking: true, clearError: !quiet);
    String? problem;
    var verified = false;
    try {
      verified = await ref.read(authServiceProvider).refreshEmailVerified();
      if (!verified) {
        problem = 'Not verified yet. Open the link in the email, then try again.';
      }
    } on AuthFailure catch (e) {
      problem = e.message;
    } catch (_) {
      problem = 'Could not check. Please try again.';
    }
    if (state.uid != uid) return;
    state = state.copyWith(
      checking: false,
      verified: verified,
      error: quiet ? null : problem,
      clearError: verified,
    );
  }

  void _cooldown(int seconds) {
    _timer?.cancel();
    state = state.copyWith(secondsLeft: seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      final left = state.secondsLeft - 1;
      state = state.copyWith(secondsLeft: left < 0 ? 0 : left);
      if (left <= 0) t.cancel();
    });
  }
}
