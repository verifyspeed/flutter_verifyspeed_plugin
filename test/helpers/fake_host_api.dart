import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_verifyspeed_plugin/src/messages.g.dart';

class FakeHostApi extends VerifySpeedHostApi {
  final List<List<Object?>> calls = [];
  final Map<int, Completer<String>> verifications = {};

  PlatformException? error;
  PlatformException? attachError;
  List<MethodMessage> methods = [];
  SessionMessage session = SessionMessage(state: SessionState.notFound);

  List<Object?> get callNames => calls.map((call) => call.first).toList();

  T _answer<T>(List<Object?> call, T value) {
    final error = this.error;

    calls.add(call);

    if (error != null) throw error;

    return value;
  }

  @override
  Future<void> attach() async {
    final error = attachError;

    calls.add(['attach']);

    if (error != null) throw error;
  }

  @override
  Future<List<MethodMessage>> initialize(String clientKey) async =>
      _answer(['initialize', clientKey], methods);

  @override
  Future<String> verifyWithDeepLink(
    int callId,
    String deepLink,
    String verificationKey,
    bool redirectToStore,
  ) async {
    final completer = _answer([
      'verifyWithDeepLink',
      deepLink,
      verificationKey,
      redirectToStore,
    ], Completer<String>());

    verifications[callId] = completer;

    return completer.future;
  }

  @override
  Future<String> validateOtp(String otpCode, String verificationKey) async =>
      _answer(['validateOtp', otpCode, verificationKey], 'token');

  @override
  Future<SessionMessage> checkInterruptedSession() async =>
      _answer(['checkInterruptedSession'], session);

  @override
  Future<void> cancel(String? verificationKey) async =>
      _answer(['cancel', verificationKey], null);

  @override
  Future<void> setCrashReporting(bool enabled) async =>
      _answer(['setCrashReporting', enabled], null);

  @override
  Future<String> nativeSdkVersion() async =>
      _answer(['nativeSdkVersion'], '2.0.0');

  Future<void> sendPending(int callId) => TestDefaultBinaryMessengerBinding
      .instance
      .defaultBinaryMessenger
      .handlePlatformMessage(
        'dev.flutter.pigeon.flutter_verifyspeed_plugin'
        '.VerifySpeedFlutterApi.onPending',
        VerifySpeedFlutterApi.pigeonChannelCodec.encodeMessage([callId]),
        (_) {},
      );
}
