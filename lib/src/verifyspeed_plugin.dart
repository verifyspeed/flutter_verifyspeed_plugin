import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_verifyspeed_plugin/src/errors/errors.dart';
import 'package:flutter_verifyspeed_plugin/src/messages.g.dart';
import 'package:flutter_verifyspeed_plugin/src/models/models.dart';

/// Verifies phone numbers with VerifySpeed.
///
/// Your backend creates each verification with your server key and gives the app
/// a verification key, and a deep link for the message methods. The app finishes
/// the verification and gets a token, which your backend exchanges for the
/// verified phone number. Never put the server key in the app.
///
/// Every failed call throws a [VerifySpeedException].
class VerifySpeedPlugin {
  VerifySpeedPlugin._(this._api);

  /// Creates a plugin that talks to [api], for the tests of this package.
  @visibleForTesting
  VerifySpeedPlugin.forTesting(VerifySpeedHostApi api) : this._(api);

  /// The plugin.
  static final VerifySpeedPlugin instance = VerifySpeedPlugin._(
    VerifySpeedHostApi(),
  );

  final VerifySpeedHostApi _api;
  final Map<int, void Function()> _onPending = {};

  int _lastCallId = 0;

  // Returns its error, because a thrown one does not cross error zones.
  Future<Object?>? _attached;

  /// Loads the verification methods that are available for your client key.
  Future<List<VerifySpeedMethod>> initialize({required String clientKey}) =>
      _call(() async {
        final methods = await _api.initialize(clientKey);

        return methods
            .map(
              (method) => VerifySpeedMethod(
                methodName: method.methodName,
                displayName: method.displayName,
              ),
            )
            .toList();
      });

  /// Verifies by message: opens the messenger, where the user sends a prepared
  /// message. Returns the token for your backend after the user came back.
  ///
  /// [deepLink] and [verificationKey] come from your backend.
  ///
  /// If the messenger is not installed, this fails with
  /// [VerifySpeedErrorType.appNotInstalled]. With [redirectToStore], its store
  /// page is opened too. The user has to start again after installing it.
  ///
  /// [onPending] is called when the user is back but the message has not arrived
  /// yet. It can be called more than once, and a result still follows.
  ///
  /// Only one message verification can run at a time. A new one ends the
  /// previous one with [VerifySpeedErrorType.cancelled].
  ///
  /// Call it again with the same [deepLink] and [verificationKey] to open the
  /// messenger again, for example if the user closed it too early. This does not
  /// give more time: 5 minutes after the first start, it fails with
  /// [VerifySpeedErrorType.verificationTimedOut] and opens nothing. If the
  /// messenger can not be opened again, [checkInterruptedSession] can still
  /// continue the verification.
  ///
  /// The user must send the message and also come back to your app within these
  /// 5 minutes. After them there is no token, even if the message arrived.
  ///
  /// If the user does not come back from the messenger, there is no result. So
  /// offer a way to give up, and call [cancel] there.
  Future<String> verifyWithDeepLink({
    required String deepLink,
    required String verificationKey,
    bool redirectToStore = true,
    void Function()? onPending,
  }) async {
    final callId = ++_lastCallId;

    if (onPending != null) {
      _onPending[callId] = Zone.current.bindCallbackGuarded(onPending);
    }

    try {
      return await _call(
        () => _api.verifyWithDeepLink(
          callId,
          deepLink,
          verificationKey,
          redirectToStore,
        ),
      );
    } finally {
      _onPending.remove(callId);
    }
  }

  /// Checks the code that the user received, and returns the token for your
  /// backend.
  ///
  /// The code is sent to the user when your backend creates the verification.
  /// Pass [otpCode] as the user typed it.
  Future<String> validateOtp({
    required String otpCode,
    required String verificationKey,
  }) => _call(() => _api.validateOtp(otpCode, verificationKey));

  /// Continues a message verification that was interrupted, for example because
  /// the system closed the app while the user was in the messenger.
  ///
  /// Call it when your app starts, and after [verifyWithDeepLink] failed with
  /// `network`, `server`, `rateLimited` or `interrupted`. A verification can be
  /// continued for 5 minutes after its start.
  ///
  /// After you got the token, the next call gives [InterruptedSessionNotFound].
  /// Calls that run at the same time can give the same token more than once.
  ///
  /// Call it only while your app is on the screen. In the background the system
  /// can block the connection, and then it fails with `network`. This can also
  /// happen just when the user comes back, so call it again after such a failure.
  Future<InterruptedSession> checkInterruptedSession() => _call(() async {
    final session = await _api.checkInterruptedSession();

    final token = session.token;
    final verificationKey = session.verificationKey;
    final expiresAt = session.expiresAtMillis;

    return switch (session.state) {
      SessionState.notFound => const InterruptedSessionNotFound(),
      SessionState.pending when verificationKey != null && expiresAt != null =>
        InterruptedSessionPending(
          deepLink: session.deepLink,
          methodName: session.methodName,
          verificationKey: verificationKey,
          expiresAt: DateTime.fromMillisecondsSinceEpoch(expiresAt),
        ),
      SessionState.completed when token != null && verificationKey != null =>
        InterruptedSessionCompleted(
          token: token,
          verificationKey: verificationKey,
        ),
      _ => throw const VerifySpeedException(
        type: VerifySpeedErrorType.unknown,
        message: 'The result is not complete',
      ),
    };
  });

  /// Stops a message verification, so that it can not be continued later. Its
  /// [verifyWithDeepLink] call fails with [VerifySpeedErrorType.cancelled].
  ///
  /// Pass the [verificationKey] when the user leaves your screen: then a newer
  /// verification is not stopped by mistake. Without it, any message
  /// verification is stopped, for example when the user signs out.
  ///
  /// Does not stop [validateOtp].
  Future<void> cancel({String? verificationKey}) =>
      _call(() => _api.cancel(verificationKey));

  /// Turns the crash reports of the VerifySpeed SDKs on or off. They are on by
  /// default, and never contain phone numbers, codes, keys or tokens.
  ///
  /// To turn them off, call this each time your app starts. Before `runApp`, call
  /// `WidgetsFlutterBinding.ensureInitialized()` first.
  Future<void> setCrashReporting(bool enabled) =>
      _call(() => _api.setCrashReporting(enabled));

  /// The version of the VerifySpeed SDK for this platform. Send it along when
  /// you ask VerifySpeed for help.
  Future<String> nativeSdkVersion() => _call(_api.nativeSdkVersion);

  Future<T> _call<T>(Future<T> Function() call) async {
    try {
      final attached = _attached ??= _attach();
      final attachError = await attached;

      if (attachError != null) {
        // The next call tries again, unless another call already did.
        if (identical(_attached, attached)) _attached = null;

        throw attachError;
      }

      return await call();
    } on PlatformException catch (error, stackTrace) {
      Error.throwWithStackTrace(error.toVerifySpeedException(), stackTrace);
    }
  }

  Future<Object?> _attach() async {
    try {
      VerifySpeedFlutterApi.setUp(_PendingReceiver(_onPending));
      await _api.attach();

      return null;
    } on Object catch (error) {
      return error;
    }
  }
}

class _PendingReceiver implements VerifySpeedFlutterApi {
  const _PendingReceiver(this._callbacks);

  final Map<int, void Function()> _callbacks;

  @override
  Future<void> onPending(int callId) async => _callbacks[callId]?.call();
}
