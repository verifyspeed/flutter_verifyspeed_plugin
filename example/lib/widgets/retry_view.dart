import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin_example/widgets/error_text.dart';

class RetryView extends StatelessWidget {
  const RetryView({required this.error, required this.onRetry, super.key});

  final String error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      ErrorText(error),
      TextButton(onPressed: onRetry, child: const Text('Try again')),
    ],
  );
}
