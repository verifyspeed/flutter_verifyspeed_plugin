import 'dart:async';

import 'package:flutter/material.dart';

/// Counts down to the end of a verification.
class TimeLeftText extends StatefulWidget {
  const TimeLeftText({required this.expiresAt, super.key});

  final DateTime expiresAt;

  @override
  State<TimeLeftText> createState() => _TimeLeftTextState();
}

class _TimeLeftTextState extends State<TimeLeftText> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer.cancel();

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.expiresAt.difference(DateTime.now());
    final seconds = left.isNegative ? 0 : left.inSeconds;
    final rest = '${seconds % 60}'.padLeft(2, '0');

    return Text('Time left: ${seconds ~/ 60}:$rest');
  }
}
