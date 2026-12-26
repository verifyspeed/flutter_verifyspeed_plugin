import 'dart:async';

import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';

final pendingSession = InterruptedSessionPending(
  verificationKey: 'key',
  deepLink: 'whatsapp://again',
  methodName: 'whatsapp-message',
  expiresAt: DateTime(2100),
);

class FakeVerifySpeedPlugin implements VerifySpeedPlugin {
  final List<String> clientKeys = [];
  final List<String> codes = [];
  final List<String> links = [];
  final List<String?> cancelled = [];

  List<InterruptedSession> sessions = [];
  VerifySpeedException? initializeError;
  VerifySpeedException? codeError;
  int checkCount = 0;

  /// The numbers of the checks that fail, from 0.
  Map<int, VerifySpeedErrorType> failedChecks = {};

  /// The result of the messenger was already on its way.
  bool isCancelTooLate = false;

  Completer<String> message = Completer();
  void Function()? onPending;

  void failMessage(VerifySpeedErrorType type) =>
      message.completeError(VerifySpeedException(type: type, message: 'log'));

  @override
  Future<List<VerifySpeedMethod>> initialize({
    required String clientKey,
  }) async {
    final error = initializeError;

    clientKeys.add(clientKey);

    if (error != null) throw error;

    return const [
      VerifySpeedMethod(
        displayName: 'WhatsApp',
        methodName: 'whatsapp-message',
      ),
      VerifySpeedMethod(displayName: 'SMS', methodName: 'sms-otp'),
    ];
  }

  @override
  Future<String> verifyWithDeepLink({
    required String deepLink,
    required String verificationKey,
    bool redirectToStore = true,
    void Function()? onPending,
  }) {
    // Like the real plugin: only one verification can run.
    if (links.isNotEmpty && !message.isCompleted) {
      failMessage(VerifySpeedErrorType.cancelled);
    }

    links.add(deepLink);

    message = Completer();
    this.onPending = onPending;

    return message.future;
  }

  @override
  Future<String> validateOtp({
    required String otpCode,
    required String verificationKey,
  }) async {
    final error = codeError;

    codes.add(otpCode);

    if (error != null) throw error;

    return 'token';
  }

  @override
  Future<InterruptedSession> checkInterruptedSession() async {
    final index = checkCount++;

    final failure = failedChecks[index];

    if (failure != null) {
      throw VerifySpeedException(type: failure, message: 'log');
    }

    return index < sessions.length
        ? sessions[index]
        : const InterruptedSessionNotFound();
  }

  @override
  Future<void> cancel({String? verificationKey}) async {
    cancelled.add(verificationKey);

    if (!message.isCompleted && !isCancelTooLate) {
      failMessage(VerifySpeedErrorType.cancelled);
    }
  }

  @override
  Future<void> setCrashReporting(bool enabled) async {}

  @override
  Future<String> nativeSdkVersion() async => '2.0.0';
}
