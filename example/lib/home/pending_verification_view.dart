import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:flutter_verifyspeed_plugin_example/extensions/extensions.dart';
import 'package:flutter_verifyspeed_plugin_example/widgets/widgets.dart';

/// The user may have closed the messenger before sending the message, so there
/// is a button that opens it again.
class PendingVerificationView extends StatelessWidget {
  const PendingVerificationView({
    required this.session,
    required this.onOpenAgain,
    super.key,
  });

  final InterruptedSessionPending session;
  final ValueChanged<InterruptedSessionPending> onOpenAgain;

  @override
  Widget build(BuildContext context) {
    final method = session.method;

    return Column(
      children: [
        const LoadingView(text: 'Waiting for your last verification'),
        const SizedBox(height: 8),
        TimeLeftText(expiresAt: session.expiresAt),
        if (method != null) ...[
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => onOpenAgain(session),
            child: Text('Open ${method.displayName} again'),
          ),
        ],
      ],
    );
  }
}
