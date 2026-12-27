import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:flutter_verifyspeed_plugin/src/messages.g.dart';

import 'helpers/fake_host_api.dart';

Matcher throwsType(VerifySpeedErrorType type) => throwsA(
  isA<VerifySpeedException>().having((error) => error.type, 'type', type),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHostApi api;
  late VerifySpeedPlugin plugin;

  setUp(() {
    api = FakeHostApi();
    plugin = VerifySpeedPlugin.forTesting(api);
  });

  Future<String> verify({void Function()? onPending}) =>
      plugin.verifyWithDeepLink(
        deepLink: 'whatsapp://send?text=1',
        onPending: onPending,
        verificationKey: 'key',
      );

  group('attach', () {
    test('runs once, before the first call', () async {
      await plugin.initialize(clientKey: 'client');
      await plugin.validateOtp(otpCode: '12345', verificationKey: 'key');

      expect(api.callNames, ['attach', 'initialize', 'validateOtp']);
    });

    test('runs once for calls that start together', () async {
      await Future.wait([plugin.cancel(), plugin.nativeSdkVersion()]);

      expect(api.callNames, ['attach', 'cancel', 'nativeSdkVersion']);
    });

    test('is tried again after it failed', () async {
      api.attachError = PlatformException(code: 'channel-error');

      await expectLater(
        plugin.nativeSdkVersion(),
        throwsType(VerifySpeedErrorType.unknown),
      );

      api.attachError = null;

      expect(await plugin.nativeSdkVersion(), '2.0.0');
    });

    test('reports its failure in every zone that waits for it', () async {
      api.attachError = PlatformException(code: 'channel-error');

      final first = plugin.nativeSdkVersion();
      final second = Completer<Object?>();

      runZonedGuarded(() async {
        try {
          await plugin.nativeSdkVersion();
        } on Object catch (error) {
          second.complete(error);
        }
      }, (_, _) {});

      await expectLater(first, throwsType(VerifySpeedErrorType.unknown));
      expect(await second.future, isA<VerifySpeedException>());
    });
  });

  test('initialize returns the methods unchanged', () async {
    const name = 'واتساپ "A"\n\\';

    api.methods = [
      MethodMessage(methodName: 'whatsapp-message', displayName: name),
    ];

    final methods = await plugin.initialize(clientKey: 'client');

    expect(methods, [
      const VerifySpeedMethod(
        methodName: 'whatsapp-message',
        displayName: name,
      ),
    ]);
    expect(api.calls.last, ['initialize', 'client']);
  });

  group('verifyWithDeepLink', () {
    test('passes its values and opens the store by default', () async {
      verify();

      await pumpEventQueue();

      expect(api.calls.last, [
        'verifyWithDeepLink',
        'whatsapp://send?text=1',
        'key',
        true,
      ]);
    });

    test('passes redirectToStore', () async {
      plugin.verifyWithDeepLink(
        deepLink: 'tg://resolve',
        verificationKey: 'key',
        redirectToStore: false,
      );

      await pumpEventQueue();

      expect(api.calls.last, [
        'verifyWithDeepLink',
        'tg://resolve',
        'key',
        false,
      ]);
    });

    test('returns the token', () async {
      final token = verify();

      await pumpEventQueue();
      api.verifications.values.single.complete('token');

      expect(await token, 'token');
    });

    test('calls onPending each time, for its own call only', () async {
      final counts = [0, 0];

      verify(onPending: () => counts[0]++);
      verify(onPending: () => counts[1]++);

      await pumpEventQueue();

      final firstCall = api.verifications.keys.first;

      await api.sendPending(firstCall);
      await api.sendPending(firstCall);

      expect(counts, [2, 0]);
    });

    test('does not call onPending after the end', () async {
      var count = 0;
      final token = verify(onPending: () => count++);

      await pumpEventQueue();

      final MapEntry(key: callId, value: call) =
          api.verifications.entries.single;

      call.complete('token');
      await token;

      await api.sendPending(callId);

      expect(count, 0);
    });

    test('reports an exception of onPending to the zone of the app', () async {
      final errors = <Object>[];
      final result = Completer<String>();

      runZonedGuarded(() async {
        result.complete(
          await verify(onPending: () => throw StateError('bug in the app')),
        );
      }, (error, _) => errors.add(error));

      await pumpEventQueue();

      final MapEntry(key: callId, value: call) =
          api.verifications.entries.single;

      await api.sendPending(callId);
      call.complete('token');

      expect(await result.future, 'token');
      expect(errors, [isA<StateError>()]);
    });
  });

  test('validateOtp passes its values and returns the token', () async {
    expect(
      await plugin.validateOtp(otpCode: '12345', verificationKey: 'key'),
      'token',
    );
    expect(api.calls.last, ['validateOtp', '12345', 'key']);
  });

  group('checkInterruptedSession', () {
    test('completed', () async {
      api.session = SessionMessage(
        state: SessionState.completed,
        token: 'token',
        verificationKey: 'key',
      );

      expect(
        await plugin.checkInterruptedSession(),
        const InterruptedSessionCompleted(
          token: 'token',
          verificationKey: 'key',
        ),
      );
    });

    test('pending', () async {
      api.session = SessionMessage(
        state: SessionState.pending,
        deepLink: 'link',
        methodName: 'method',
        verificationKey: 'key',
        expiresAtMillis: 1000,
      );

      expect(
        await plugin.checkInterruptedSession(),
        InterruptedSessionPending(
          deepLink: 'link',
          methodName: 'method',
          verificationKey: 'key',
          expiresAt: DateTime.fromMillisecondsSinceEpoch(1000),
        ),
      );
    });

    test('pending without a link', () async {
      api.session = SessionMessage(
        state: SessionState.pending,
        verificationKey: 'key',
        expiresAtMillis: 1000,
      );

      expect(
        await plugin.checkInterruptedSession(),
        InterruptedSessionPending(
          deepLink: null,
          methodName: null,
          verificationKey: 'key',
          expiresAt: DateTime.fromMillisecondsSinceEpoch(1000),
        ),
      );
    });

    test('pending without a key or an end is an error', () async {
      for (final session in [
        SessionMessage(state: SessionState.pending, expiresAtMillis: 1000),
        SessionMessage(state: SessionState.pending, verificationKey: 'key'),
      ]) {
        api.session = session;

        await expectLater(
          plugin.checkInterruptedSession(),
          throwsType(VerifySpeedErrorType.unknown),
        );
      }
    });

    test('not found', () async {
      expect(
        await plugin.checkInterruptedSession(),
        const InterruptedSessionNotFound(),
      );
    });

    test('completed without a token is an error', () async {
      api.session = SessionMessage(
        state: SessionState.completed,
        verificationKey: 'key',
      );

      await expectLater(
        plugin.checkInterruptedSession(),
        throwsType(VerifySpeedErrorType.unknown),
      );
    });
  });

  test('cancel passes the key, or null for any verification', () async {
    await plugin.cancel(verificationKey: 'key');

    expect(api.calls.last, ['cancel', 'key']);

    await plugin.cancel();

    expect(api.calls.last, ['cancel', null]);
  });

  test('cancel stays behind a verification that was started before', () async {
    verify();

    await plugin.cancel();

    expect(api.callNames, ['attach', 'verifyWithDeepLink', 'cancel']);
  });

  test('setCrashReporting passes its value', () async {
    await plugin.setCrashReporting(false);

    expect(api.calls.last, ['setCrashReporting', false]);
  });

  group('errors', () {
    const types = {
      'Unknown': VerifySpeedErrorType.unknown,
      'Server': VerifySpeedErrorType.server,
      'Client': VerifySpeedErrorType.client,
      'AppNotInstalled': VerifySpeedErrorType.appNotInstalled,
      'VerificationFailed': VerifySpeedErrorType.verificationFailed,
      'ClientKeyNotSet': VerifySpeedErrorType.clientKeyNotSet,
      'InvalidDeepLink': VerifySpeedErrorType.invalidDeepLink,
      'Network': VerifySpeedErrorType.network,
      'InsufficientBalance': VerifySpeedErrorType.insufficientBalance,
      'RateLimited': VerifySpeedErrorType.rateLimited,
      'InvalidOtp': VerifySpeedErrorType.invalidOtp,
      'VerificationNotActive': VerifySpeedErrorType.verificationNotActive,
      'VerificationTimedOut': VerifySpeedErrorType.verificationTimedOut,
      'UserCancelled': VerifySpeedErrorType.userCancelled,
      'ActivityNotSet': VerifySpeedErrorType.activityNotSet,
      'Cancelled': VerifySpeedErrorType.cancelled,
      'Interrupted': VerifySpeedErrorType.interrupted,
    };

    test('every type is covered here', () {
      expect(types.values.toSet(), VerifySpeedErrorType.values.toSet());
    });

    for (final MapEntry(key: name, value: type) in types.entries) {
      test('$name becomes $type', () async {
        api.error = PlatformException(code: name, message: 'text');

        await expectLater(
          plugin.validateOtp(otpCode: '1', verificationKey: 'key'),
          throwsType(type),
        );
      });
    }

    for (final name in ['SomethingNew', 'channel-error', '']) {
      test('"$name" becomes unknown', () async {
        api.error = PlatformException(code: name);

        await expectLater(
          plugin.cancel(),
          throwsType(VerifySpeedErrorType.unknown),
        );
      });
    }

    test('have a text when the native side sends none', () async {
      api.error = PlatformException(code: 'Server');

      await expectLater(
        plugin.cancel(),
        throwsA(
          isA<VerifySpeedException>().having(
            (error) => error.message,
            'message',
            'No details',
          ),
        ),
      );
    });

    test('keep the message, code and HTTP status', () async {
      api.error = PlatformException(
        code: 'VerificationTimedOut',
        message: 'text',
        details: {'code': 'A1', 'httpStatus': 400},
      );

      await expectLater(
        plugin.checkInterruptedSession(),
        throwsA(
          isA<VerifySpeedException>()
              .having((error) => error.message, 'message', 'text')
              .having((error) => error.code, 'code', 'A1')
              .having((error) => error.httpStatus, 'httpStatus', 400),
        ),
      );
    });

    test('have no code and HTTP status without usable details', () async {
      for (final details in [
        null,
        'text',
        {'code': 7, 'httpStatus': '400'},
      ]) {
        api.error = PlatformException(code: 'Server', details: details);

        await expectLater(
          plugin.initialize(clientKey: 'client'),
          throwsA(
            isA<VerifySpeedException>()
                .having((error) => error.code, 'code', isNull)
                .having((error) => error.httpStatus, 'httpStatus', isNull),
          ),
        );
      }
    });

    test('of a verification reach the caller', () async {
      final token = verify();

      await pumpEventQueue();
      api.verifications.values.single.completeError(
        PlatformException(code: 'Cancelled'),
      );

      await expectLater(token, throwsType(VerifySpeedErrorType.cancelled));
    });
  });
}
