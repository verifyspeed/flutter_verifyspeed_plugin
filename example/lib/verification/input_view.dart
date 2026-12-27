import 'package:flutter/material.dart';

class InputView extends StatelessWidget {
  const InputView({
    required this.label,
    required this.button,
    required this.controller,
    required this.onSubmitted,
    super.key,
  });

  final String label;
  final String button;
  final TextEditingController controller;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        controller: controller,
        keyboardType: TextInputType.phone,
        onSubmitted: (_) => onSubmitted(),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: onSubmitted, child: Text(button)),
    ],
  );
}
