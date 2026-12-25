import 'package:flutter/foundation.dart';

/// Thrown when a call of `VerifySpeedPlugin` fails.
///
/// Decide by [type] what to do. Show your own text to the user, not [message].
@immutable
final class VerifySpeedException implements Exception {
  /// Creates an exception.
  const VerifySpeedException({
    required this.type,
    required this.message,
    this.code,
    this.httpStatus,
  });

  /// The kind of error.
  final VerifySpeedErrorType type;

  /// Details for your logs. Not meant for users.
  final String message;

  /// The error code of the VerifySpeed service, if there is one. Send it along
  /// when you ask VerifySpeed for help.
  final String? code;

  /// The HTTP status, if there is one.
  final int? httpStatus;

  @override
  String toString() => 'VerifySpeedException(${type.name}): $message';
}

/// The kinds of [VerifySpeedException].
///
/// More can be added in later versions, so handle the ones that you do not know
/// like [unknown].
enum VerifySpeedErrorType {
  /// Something unexpected went wrong. Let the user start again.
  unknown,

  /// The VerifySpeed service has a problem.
  ///
  /// For a message verification, call `checkInterruptedSession`. For a code, let
  /// the user send the same code again after a short wait.
  server,

  /// The request was not accepted, for example because the verification key is
  /// empty or not valid.
  client,

  /// The messenger is not installed. Let the user start again after installing
  /// it, or offer another method.
  appNotInstalled,

  /// The verification did not succeed. Create a new one.
  verificationFailed,

  /// The client key is empty or not valid.
  clientKeyNotSet,

  /// The deep link can not be opened. Create a new verification.
  invalidDeepLink,

  /// There is no connection, or it failed. Handle it like [server].
  network,

  /// The balance of your VerifySpeed account is not sufficient.
  insufficientBalance,

  /// Too many requests. Handle it like [server].
  rateLimited,

  /// The code is empty or wrong. Let the user enter it again.
  invalidOtp,

  /// The verification is not active, for example because its code was already
  /// used. Create a new one.
  verificationNotActive,

  /// The user did not finish the verification in time. Create a new one.
  verificationTimedOut,

  /// iOS only: the user did not allow opening the messenger. Offer the button
  /// again.
  userCancelled,

  /// Android only: the app has no visible screen that can open the messenger.
  activityNotSet,

  /// Your app called `cancel`, or started another message verification.
  /// Usually there is nothing to show to the user.
  cancelled,

  /// Android only: the screen that started the verification was closed by the
  /// system. Call `checkInterruptedSession` to continue.
  interrupted,
}
