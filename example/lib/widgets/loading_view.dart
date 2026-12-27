import 'package:flutter/material.dart';

class LoadingView extends StatelessWidget {
  const LoadingView({this.text, super.key});

  final String? text;

  @override
  Widget build(BuildContext context) {
    final text = this.text;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        if (text != null) ...[
          const SizedBox(height: 16),
          Text(text, textAlign: TextAlign.center),
        ],
      ],
    );
  }
}
