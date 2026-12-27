import 'package:flutter/material.dart';

class VerifiedView extends StatelessWidget {
  const VerifiedView({required this.phoneNumber, super.key});

  final String phoneNumber;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      const Icon(Icons.check_circle, size: 64, color: Colors.green),
      const SizedBox(height: 16),
      const Text('Verified'),
      Text(phoneNumber, style: Theme.of(context).textTheme.headlineSmall),
    ],
  );
}
