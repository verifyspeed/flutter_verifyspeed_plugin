import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin_example/widgets/widgets.dart';

/// Always offers a way to give up, because a user who does not come back from
/// the messenger never gets a result.
class WaitingView extends StatelessWidget {
  const WaitingView({
    required this.isPending,
    required this.onCancel,
    required this.messenger,
    required this.onOpenAgain,
    this.expiresAt,
    super.key,
  });

  final bool isPending;
  final String messenger;
  final VoidCallback onCancel;
  final VoidCallback onOpenAgain;
  final DateTime? expiresAt;

  @override
  Widget build(BuildContext context) {
    final expiresAt = this.expiresAt;

    return Column(
      children: [
        LoadingView(
          text: isPending
              ? 'Waiting for your message'
              : 'Send the message, then come back',
        ),
        if (expiresAt != null) ...[
          const SizedBox(height: 8),
          TimeLeftText(expiresAt: expiresAt),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: onOpenAgain,
          child: Text('Open $messenger again'),
        ),
        TextButton(onPressed: onCancel, child: const Text('Cancel')),
      ],
    );
  }
}
