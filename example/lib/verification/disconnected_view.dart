import 'package:flutter/material.dart';

class DisconnectedView extends StatelessWidget {
  const DisconnectedView({
    required this.onCancel,
    required this.onCheckAgain,
    super.key,
  });

  final VoidCallback onCancel;
  final VoidCallback onCheckAgain;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      FilledButton(onPressed: onCheckAgain, child: const Text('Check again')),
      TextButton(onPressed: onCancel, child: const Text('Cancel')),
    ],
  );
}
