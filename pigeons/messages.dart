// Input for Pigeon. After a change, run:
// dart run pigeon --input pigeons/messages.dart
// dart format lib/src/messages.g.dart
// ignore_for_file: public_member_api_docs
import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'flutter_verifyspeed_plugin',
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut:
        'android/src/main/kotlin/co/verifyspeed/flutter_verifyspeed_plugin/Messages.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'co.verifyspeed.flutter_verifyspeed_plugin',
    ),
    swiftOut:
        'ios/flutter_verifyspeed_plugin/Sources/flutter_verifyspeed_plugin/Messages.g.swift',
  ),
)
class MethodMessage {
  MethodMessage({required this.methodName, required this.displayName});

  final String methodName;
  final String displayName;
}

enum SessionState { completed, pending, notFound }

class SessionMessage {
  SessionMessage({
    required this.state,
    this.token,
    this.deepLink,
    this.methodName,
    this.verificationKey,
    this.expiresAtMillis,
  });

  final SessionState state;
  final String? token;
  final String? deepLink;
  final String? methodName;
  final String? verificationKey;
  final int? expiresAtMillis;
}

@HostApi()
abstract class VerifySpeedHostApi {
  /// Called once, before the first other call.
  void attach();

  @asyncCallback
  List<MethodMessage> initialize(String clientKey);

  @asyncCallback
  String verifyWithDeepLink(
    int callId,
    String deepLink,
    String verificationKey,
    bool redirectToStore,
  );

  @asyncCallback
  String validateOtp(String otpCode, String verificationKey);

  @asyncCallback
  SessionMessage checkInterruptedSession();

  void cancel(String? verificationKey);

  void setCrashReporting(bool enabled);

  String nativeSdkVersion();
}

@FlutterApi()
abstract class VerifySpeedFlutterApi {
  @asyncCallback
  void onPending(int callId);
}
