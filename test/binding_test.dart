import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';

import 'helpers/fake_host_api.dart';

void main() {
  // The only test of this file, because the binding stays once it is there.
  test(
    'a call before the binding is there does not break later calls',
    () async {
      final api = FakeHostApi();
      final plugin = VerifySpeedPlugin.forTesting(api);

      await expectLater(
        plugin.setCrashReporting(false),
        throwsA(isA<FlutterError>()),
      );

      TestWidgetsFlutterBinding.ensureInitialized();

      await plugin.setCrashReporting(false);

      expect(api.callNames, ['attach', 'setCrashReporting']);
    },
  );
}
