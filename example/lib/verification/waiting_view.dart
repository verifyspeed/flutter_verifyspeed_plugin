import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin_example/widgets/widgets.dart';

/// Always offers a way to give up, because a user who does not come back from
/// the messenger never gets a result.
class WaitingView extends StatelessWidget {
  const WaitingView({
    required this.isPending,
    required this.onCancel,
    super.key,
  });

  final bool isPending;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      LoadingView(
        text: isPending
            ? 'Waiting for your message'
            : 'Send the message, then come back',
      ),
      const SizedBox(height: 16),
      TextButton(onPressed: onCancel, child: const Text('Cancel')),
    ],
  );
}
