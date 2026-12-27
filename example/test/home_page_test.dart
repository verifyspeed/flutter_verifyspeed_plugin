import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:flutter_verifyspeed_plugin_example/backend/backend.dart';
import 'package:flutter_verifyspeed_plugin_example/home/home_page.dart';
import 'package:flutter_verifyspeed_plugin_example/settings/keys.dart';

import 'helpers/helpers.dart';

void main() {
  late FakeBackend backend;
  late FakeVerifySpeedPlugin plugin;

  setUp(() {
    backend = FakeBackend();
    plugin = FakeVerifySpeedPlugin();
  });

  Future<void> open(
    WidgetTester tester, {
    Keys keys = const Keys(client: 'client', server: 'server'),
  }) => tester.pumpPage(
    HomePage(keys: keys, plugin: plugin, createBackend: (_) => backend),
  );

  testWidgets('the methods of the client key are listed', (tester) async {
    await open(tester);

    expect(plugin.clientKeys, ['client']);
    expect(find.text('WhatsApp'), findsOneWidget);
    expect(find.text('SMS'), findsOneWidget);
  });

  testWidgets('without keys the settings are offered', (tester) async {
    await open(
      tester,
      keys: const Keys(client: '', server: ''),
    );

    expect(plugin.clientKeys, isEmpty);

    await tester.tapText('Add your keys');
    await tester.settle();
    await tester.enterText(find.byType(TextField).first, ' new client ');
    await tester.enterText(find.byType(TextField).last, 'new server');
    await tester.tapText('Save');
    await tester.settle();

    expect(plugin.clientKeys, ['new client']);
    expect(find.text('WhatsApp'), findsOneWidget);
  });

  testWidgets('a new client key loads its methods', (tester) async {
    await open(tester);
    await tester.tap(find.byTooltip('Settings'));
    await tester.settle();
    await tester.enterText(find.byType(TextField).first, 'other client');
    await tester.tapText('Save');
    await tester.settle();

    expect(plugin.clientKeys, ['client', 'other client']);
  });

  testWidgets('a failure to load the methods can be repeated', (tester) async {
    plugin.initializeError = const VerifySpeedException(
      type: VerifySpeedErrorType.network,
      message: 'log',
    );
    await open(tester);

    expect(find.text('log'), findsNothing);

    plugin.initializeError = null;
    await tester.tapText('Try again');

    expect(find.text('WhatsApp'), findsOneWidget);
  });

  testWidgets('a verification from before the restart is continued', (
    tester,
  ) async {
    plugin.sessions = [
      pendingSession,
      const InterruptedSessionCompleted(token: 'token', verificationKey: 'key'),
    ];
    await open(tester);

    expect(plugin.checkCount, 1);
    expect(find.text('Waiting for your last verification'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.settle();

    expect(plugin.checkCount, 2);
    expect(find.text('Verified: +9647700000000'), findsOneWidget);
  });

  testWidgets('the messenger can be opened again after a restart', (
    tester,
  ) async {
    plugin.sessions = List.filled(9, pendingSession);
    await open(tester);
    await tester.tapText('Open WhatsApp again');

    expect(plugin.links, ['whatsapp://again']);
    expect(backend.created, isEmpty);

    plugin.message.complete('token');
    await tester.settle();
    await tester.pump(const Duration(seconds: 10));

    expect(plugin.checkCount, 1);
    expect(backend.tokens, ['token']);
    expect(find.text('+9647700000000'), findsOneWidget);
  });

  testWidgets('the time that is left is shown, also after opening again', (
    tester,
  ) async {
    final session = InterruptedSessionPending(
      deepLink: 'whatsapp://again',
      methodName: 'whatsapp-message',
      verificationKey: 'key',
      expiresAt: DateTime.now().add(const Duration(minutes: 3, seconds: 9)),
    );
    String shown() =>
        tester.widget<Text>(find.textContaining('Time left: 3:0')).data!;

    plugin.sessions = List.filled(9, session);
    await open(tester);

    final before = shown();

    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 1100)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(shown(), isNot(before));

    await tester.tapText('Open WhatsApp again');

    expect(find.text('Waiting for your last verification'), findsNothing);
    expect(shown(), isNot(before));

    await tester.tapText('Open WhatsApp again');

    expect(plugin.links, hasLength(2));
    expect(shown(), isNot(before));

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('the time that is left is never negative', (tester) async {
    plugin.sessions = [
      InterruptedSessionPending(
        deepLink: null,
        methodName: null,
        verificationKey: 'key',
        expiresAt: DateTime.now().subtract(const Duration(minutes: 1)),
      ),
    ];
    await open(tester);

    expect(find.text('Time left: 0:00'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('without a link there is no button to open the messenger', (
    tester,
  ) async {
    plugin.sessions = [
      InterruptedSessionPending(
        deepLink: null,
        methodName: 'whatsapp-message',
        verificationKey: 'key',
        expiresAt: DateTime(2100),
      ),
    ];
    await open(tester);

    expect(find.text('Waiting for your last verification'), findsOneWidget);
    expect(find.textContaining('again'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('nothing is asked while the user is in another app', (
    tester,
  ) async {
    plugin.sessions = [
      pendingSession,
      const InterruptedSessionCompleted(token: 'token', verificationKey: 'key'),
    ];
    await open(tester);
    tester.leaveApp();
    await tester.pump(const Duration(seconds: 30));

    expect(plugin.checkCount, 1);

    tester.returnToApp();
    await tester.pump(const Duration(seconds: 3));
    await tester.settle();

    expect(find.text('Verified: +9647700000000'), findsOneWidget);
  });

  testWidgets('nothing is asked before the app is active again', (
    tester,
  ) async {
    plugin.sessions = [
      pendingSession,
      const InterruptedSessionNotFound(),
    ];
    await open(tester);
    tester.binding.handleAppLifecycleStateChanged(.inactive);
    await tester.pump(const Duration(seconds: 30));

    expect(plugin.checkCount, 1);

    tester.binding.handleAppLifecycleStateChanged(.resumed);
    await tester.pump(const Duration(seconds: 3));

    expect(plugin.checkCount, 2);
  });

  testWidgets('a short loss of the connection is no error', (tester) async {
    plugin
      ..failedChecks = {0: .network, 1: .network}
      ..sessions = const [
        InterruptedSessionNotFound(),
        InterruptedSessionNotFound(),
        InterruptedSessionCompleted(token: 'token', verificationKey: 'key'),
      ];
    await open(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.settle();

    expect(find.text('There is no connection.'), findsNothing);

    await tester.pump(const Duration(seconds: 3));
    await tester.settle();

    expect(find.text('Verified: +9647700000000'), findsOneWidget);
  });

  testWidgets('a longer loss of the connection is shown', (tester) async {
    plugin.failedChecks = {0: .network, 1: .network, 2: .network};
    await open(tester);
    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));
    await tester.settle();

    expect(plugin.checkCount, 3);
    expect(find.text('There is no connection.'), findsOneWidget);
  });

  testWidgets('only failures in a row count', (tester) async {
    plugin
      ..failedChecks = {0: .network, 1: .network, 3: .network}
      ..sessions = List.filled(3, pendingSession);
    await open(tester);

    for (var check = 1; check < 5; check++) {
      await tester.pump(const Duration(seconds: 3));
      await tester.settle();
    }

    expect(plugin.checkCount, 5);
    expect(find.text('There is no connection.'), findsNothing);
  });

  testWidgets('another failure is shown at once', (tester) async {
    plugin.failedChecks = {0: .server};
    await open(tester);

    expect(find.textContaining('Something went wrong'), findsOneWidget);
  });

  testWidgets('a token is not lost if the backend fails', (tester) async {
    backend.error = const BackendException('No connection');
    plugin.sessions = const [
      InterruptedSessionCompleted(token: 'token', verificationKey: 'key'),
    ];
    await open(tester);

    expect(find.text('No connection'), findsOneWidget);

    backend.error = null;
    await tester.tapText('Try again');

    expect(backend.tokens, ['token', 'token']);
    expect(find.text('Verified: +9647700000000'), findsOneWidget);
  });

  testWidgets('nothing is shown if there is nothing to continue', (
    tester,
  ) async {
    await open(tester);
    await tester.pump(const Duration(seconds: 10));

    expect(plugin.checkCount, 1);
    expect(find.textContaining('last verification'), findsNothing);
  });

  testWidgets('a new verification ends the checks for the old one', (
    tester,
  ) async {
    plugin.sessions = List.filled(9, pendingSession);
    await open(tester);
    await tester.tapText('WhatsApp');
    await tester.pump(const Duration(seconds: 10));

    expect(plugin.checkCount, 1);
    expect(find.text('Open WhatsApp'), findsOneWidget);
  });
}
