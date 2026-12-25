import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';

void main() {
  // Not const, because equal constants are the same object.
  VerifySpeedMethod method(String name, String displayName) =>
      VerifySpeedMethod(methodName: name, displayName: displayName);

  InterruptedSessionCompleted completed(String token, String key) =>
      InterruptedSessionCompleted(token: token, verificationKey: key);

  test('methods with the same values are equal', () {
    expect(method('a', 'A'), method('a', 'A'));
    expect(method('a', 'A').hashCode, method('a', 'A').hashCode);
    expect(method('a', 'A'), isNot(method('b', 'A')));
    expect(method('a', 'A'), isNot(method('a', 'B')));
  });

  test('sessions with the same values are equal', () {
    expect(completed('t', 'k'), completed('t', 'k'));
    expect(completed('t', 'k').hashCode, completed('t', 'k').hashCode);
    expect(completed('t', 'k'), isNot(completed('u', 'k')));
    expect(completed('t', 'k'), isNot(completed('t', 'l')));
    expect(
      const InterruptedSessionPending(),
      isNot(const InterruptedSessionNotFound()),
    );
  });

  test('a completed session does not print its token or key', () {
    expect(
      completed('t0ken', 'k3y').toString(),
      'InterruptedSessionCompleted',
    );
  });

  test('a method prints its names', () {
    expect(method('a', 'A').toString(), 'VerifySpeedMethod(a, A)');
  });

  test('an exception prints its type and message', () {
    const error = VerifySpeedException(
      type: VerifySpeedErrorType.invalidOtp,
      message: 'message',
    );

    expect(error.toString(), 'VerifySpeedException(invalidOtp): message');
  });
}
