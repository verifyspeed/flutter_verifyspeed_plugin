import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';

extension PendingMethod on InterruptedSessionPending {
  /// Null if the messenger can not be opened again.
  VerifySpeedMethod? get method {
    final name = methodName;
    final messenger = switch (name) {
      'viber-message' => 'Viber',
      'telegram-message' => 'Telegram',
      'whatsapp-message' => 'WhatsApp',
      _ => null,
    };

    if (name == null || messenger == null || deepLink == null) return null;

    return VerifySpeedMethod(methodName: name, displayName: messenger);
  }
}
