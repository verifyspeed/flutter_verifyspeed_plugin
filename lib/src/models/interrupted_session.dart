import 'package:flutter/foundation.dart';

/// What `VerifySpeedPlugin.checkInterruptedSession` found.
///
/// ```dart
/// switch (await VerifySpeedPlugin.instance.checkInterruptedSession()) {
///   case InterruptedSessionCompleted(:final token):
///     // Send the token to your backend.
///   case InterruptedSessionPending():
///     // Ask again in a few seconds.
///   case InterruptedSessionNotFound():
///     // There is nothing to continue.
/// }
/// ```
@immutable
sealed class InterruptedSession {
  const InterruptedSession._();
}

/// The user finished the verification.
final class InterruptedSessionCompleted extends InterruptedSession {
  /// Creates the result of a finished verification.
  const InterruptedSessionCompleted({
    required this.token,
    required this.verificationKey,
  }) : super._();

  /// The token to send to your backend.
  final String token;

  /// The key of the verification that was finished. Compare it with the
  /// verification that your app started for this user.
  final String verificationKey;

  @override
  bool operator ==(Object other) =>
      other is InterruptedSessionCompleted &&
      other.token == token &&
      other.verificationKey == verificationKey;

  @override
  int get hashCode => Object.hash(token, verificationKey);

  /// Does not contain the token or the key, so that it is safe to log.
  @override
  String toString() => 'InterruptedSessionCompleted';
}

/// The user can still finish the verification. Ask again in a few seconds.
final class InterruptedSessionPending extends InterruptedSession {
  /// Creates the result of a verification that is not finished yet.
  const InterruptedSessionPending() : super._();

  @override
  bool operator ==(Object other) => other is InterruptedSessionPending;

  @override
  int get hashCode => (InterruptedSessionPending).hashCode;

  @override
  String toString() => 'InterruptedSessionPending';
}

/// There is no verification to continue.
///
/// If you got [InterruptedSessionPending] before, the verification has expired
/// or was cancelled: let the user start a new one.
final class InterruptedSessionNotFound extends InterruptedSession {
  /// Creates the result for when there is nothing to continue.
  const InterruptedSessionNotFound() : super._();

  @override
  bool operator ==(Object other) => other is InterruptedSessionNotFound;

  @override
  int get hashCode => (InterruptedSessionNotFound).hashCode;

  @override
  String toString() => 'InterruptedSessionNotFound';
}
