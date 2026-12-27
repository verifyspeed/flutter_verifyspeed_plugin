import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';

void main() {
  // Not const, because equal constants are the same object.
  VerifySpeedMethod method(String name, String displayName) =>
      VerifySpeedMethod(methodName: name, displayName: displayName);

  InterruptedSessionCompleted completed(String token, String key) =>
      InterruptedSessionCompleted(token: token, verificationKey: key);

  InterruptedSessionPending pending(
    String? link,
    String? method,
    String key, [
    int expiresAt = 1,
  ]) => InterruptedSessionPending(
    deepLink: link,
    methodName: method,
    verificationKey: key,
    expiresAt: DateTime.fromMillisecondsSinceEpoch(expiresAt),
  );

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
    expect(pending('l', 'm', 'k'), pending('l', 'm', 'k'));
    expect(pending('l', 'm', 'k').hashCode, pending('l', 'm', 'k').hashCode);
    expect(pending('l', 'm', 'k'), isNot(pending('x', 'm', 'k')));
    expect(pending('l', 'm', 'k'), isNot(pending('l', 'x', 'k')));
    expect(pending('l', 'm', 'k'), isNot(pending('l', 'm', 'x')));
    expect(pending('l', 'm', 'k'), isNot(pending('l', 'm', 'k', 2)));
    expect(
      pending(null, null, 'k'),
      isNot(const InterruptedSessionNotFound()),
    );
  });

  test('a completed session does not print its token or key', () {
    expect(
      completed('t0ken', 'k3y').toString(),
      'InterruptedSessionCompleted',
    );
  });

  test('a pending session does not print its link or key', () {
    expect(
      pending('l1nk', 'm', 'k3y').toString(),
      'InterruptedSessionPending',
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
