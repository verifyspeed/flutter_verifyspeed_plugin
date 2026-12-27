import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

extension WidgetTesterExtension on WidgetTester {
  /// Taps a button, and lets the calls that it starts finish. Does not wait for
  /// animations, because a progress indicator never stops.
  Future<void> tapText(String text) async {
    await tap(find.text(text));
    await settle();
  }

  Future<void> settle() async {
    await pump();
    await pump(const Duration(milliseconds: 400));
    await pump();
  }

  /// The user goes to another app.
  void leaveApp() => _changeState(const [.inactive, .hidden, .paused]);

  void returnToApp() => _changeState(const [.hidden, .inactive, .resumed]);

  void _changeState(List<AppLifecycleState> states) =>
      states.forEach(binding.handleAppLifecycleStateChanged);

  Future<void> pumpPage(Widget page) async {
    await pumpWidget(MaterialApp(home: page));
    await settle();
  }
}
