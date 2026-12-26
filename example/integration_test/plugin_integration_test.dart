import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:integration_test/integration_test.dart';

/// Uses the real SDKs, only with input that they refuse by themselves. So no
/// verification is created, and nothing is billed.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final plugin = VerifySpeedPlugin.instance;

  Matcher failsWith(VerifySpeedErrorType type) => throwsA(
    isA<VerifySpeedException>().having((error) => error.type, 'type', type),
  );

  setUpAll(() => plugin.setCrashReporting(false));

  test('the native SDK is the expected one', () async {
    expect(
      await plugin.nativeSdkVersion(),
      Platform.isAndroid ? '2.0.0-rc.3' : '2.0.0-rc.2',
    );
  });

  test('an empty client key is refused', () async {
    await expectLater(
      plugin.initialize(clientKey: ' '),
      failsWith(VerifySpeedErrorType.clientKeyNotSet),
    );
  });

  test('an empty code is refused', () async {
    await expectLater(
      plugin.validateOtp(otpCode: ' ', verificationKey: 'key'),
      failsWith(VerifySpeedErrorType.invalidOtp),
    );
  });

  test('an empty verification key is refused', () async {
    await expectLater(
      plugin.validateOtp(otpCode: '123456', verificationKey: ' '),
      failsWith(VerifySpeedErrorType.client),
    );
    await expectLater(
      plugin.verifyWithDeepLink(deepLink: 'tg://', verificationKey: ' '),
      failsWith(VerifySpeedErrorType.client),
    );
  });

  test('a bad link is refused, and leaves nothing to continue', () async {
    await expectLater(
      plugin.verifyWithDeepLink(
        deepLink: 'not a link',
        verificationKey: 'key',
      ),
      failsWith(VerifySpeedErrorType.invalidDeepLink),
    );
    expect(
      await plugin.checkInterruptedSession(),
      const InterruptedSessionNotFound(),
    );
  });

  test('cancel works without a running verification', () async {
    await plugin.cancel();
    await plugin.cancel(verificationKey: 'key');
  });
}
