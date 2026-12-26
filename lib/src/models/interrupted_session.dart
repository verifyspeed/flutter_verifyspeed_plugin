import 'package:flutter/foundation.dart';

/// What `VerifySpeedPlugin.checkInterruptedSession` found.
///
/// ```dart
/// switch (await VerifySpeedPlugin.instance.checkInterruptedSession()) {
///   case InterruptedSessionCompleted(:final token):
///     // Send the token to your backend.
///   case InterruptedSessionPending(:final deepLink, :final verificationKey):
///     // Ask again in a few seconds, and offer to open the messenger again.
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
///
/// The user may have left the messenger before sending the message. So you can
/// offer a button that opens it again: call `VerifySpeedPlugin.verifyWithDeepLink`
/// with [deepLink] and [verificationKey]. It continues the same verification in
/// the time that is left, and returns its token.
final class InterruptedSessionPending extends InterruptedSession {
  /// Creates the result of a verification that is not finished yet.
  const InterruptedSessionPending({
    required this.deepLink,
    required this.methodName,
    required this.verificationKey,
    required this.expiresAt,
  }) : super._();

  /// The link that opens the messenger.
  ///
  /// Null if it is not known: then let the user start a new verification.
  final String? deepLink;

  /// The method of the verification, like `VerifySpeedMethod.methodName`, for
  /// the text or the icon of your button. Null if it is not known.
  final String? methodName;

  /// The key of the verification that can be continued. Compare it with the
  /// verification that your app started for this user.
  final String verificationKey;

  /// When the time for this verification is over, in local time. Opening the
  /// messenger again does not change it. Use it to show the time that is left.
  /// It can pass while you show it.
  final DateTime expiresAt;

  @override
  bool operator ==(Object other) =>
      other is InterruptedSessionPending &&
      other.deepLink == deepLink &&
      other.methodName == methodName &&
      other.verificationKey == verificationKey &&
      other.expiresAt == expiresAt;

  @override
  int get hashCode =>
      Object.hash(deepLink, methodName, verificationKey, expiresAt);

  /// Does not contain the link or the key, so that it is safe to log.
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
