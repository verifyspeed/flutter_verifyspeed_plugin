import 'package:flutter/widgets.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';

extension ContinueVerification on VerifySpeedPlugin {
  /// Asks every 3 seconds until the interrupted verification has a result.
  ///
  /// Asks only while the app is active, because the system can block the
  /// connection of an app in the background. A connection can also fail just
  /// when the user comes back, so only the third failure in a row is an error.
  ///
  /// Returns null if there is nothing to continue, or if [isActive] ends it.
  Future<InterruptedSessionCompleted?> continueVerification({
    required bool Function() isActive,
    void Function(InterruptedSessionPending session)? onPending,
  }) async {
    var failureCount = 0;

    while (isActive()) {
      if (_isAppActive) {
        try {
          switch (await checkInterruptedSession()) {
            case final InterruptedSessionCompleted session:
              return session;
            case InterruptedSessionNotFound():
              return null;
            case final InterruptedSessionPending session:
              failureCount = 0;

              if (isActive()) onPending?.call(session);
          }
        } on VerifySpeedException catch (error) {
          failureCount++;

          if (error.type != .network || failureCount == 3) rethrow;
        }
      }

      await Future<void>.delayed(const Duration(seconds: 3));
    }

    return null;
  }

  bool get _isAppActive => switch (WidgetsBinding.instance.lifecycleState) {
    null || .resumed => true,
    _ => false,
  };
}
