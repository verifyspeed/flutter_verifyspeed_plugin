# From 0.0.x to 2.0

Version 2.0 is built on the new VerifySpeed SDKs. Calls return their result instead of using callbacks, and every error has the same type.

This guide is for apps that use `flutter_verifyspeed_plugin` directly.

## Your project

- Flutter 3.44 or later is required.
- **Android:** if you added the JitPack repository or `VerifySpeed_Android_SDK` only for VerifySpeed, remove them.
- **iOS:** set the minimum version of your app to iOS 15. If your `Podfile` has a line for `VerifySpeed_IOS_SDK`, remove it: the plugin contains the SDK.
- **iOS:** add `whatsapp`, `tg` and `viber` to `LSApplicationQueriesSchemes`, see the [README](README.md#install).

## Your code

| 0.0.x | 2.0 |
|---|---|
| `setClientKey(key)`, then `initialize()` | `initialize(clientKey: key)` |
| `initialize()` returns a JSON text | It returns a list of `VerifySpeedMethod` |
| `verifyPhoneNumberWithDeepLink(...)` with callbacks | `verifyWithDeepLink(...)` returns the token |
| `verifyPhoneNumberWithOtp(...)` | Remove it. Your backend sends the phone number when it creates the verification |
| `validateOtp(...)` with callbacks | `validateOtp(...)` returns the token |
| `checkInterruptedSession(onSuccess: ...)` | `checkInterruptedSession()` returns completed, pending or not found |
| `notifyOnResumed()` | Remove it. The plugin notices by itself that the user is back |
| `VerifySpeedError` | `VerifySpeedException`. Every failed call throws it |
| `notFoundVerificationMethod`, `invalidPhoneNumber`, `activeSessionNotFound` | These error types are removed. See the [new types](README.md#errors) |

New in 2.0: `cancel`, `onPending`, `setCrashReporting` and `nativeSdkVersion`.

### Message

Before:

```dart
await VerifySpeedPlugin.instance.verifyPhoneNumberWithDeepLink(
  deepLink: deepLink,
  verificationKey: verificationKey,
  onSuccess: (token) => sendToBackend(token),
  onFailure: (error) => showError(error),
);
```

After:

```dart
try {
  final token = await VerifySpeedPlugin.instance.verifyWithDeepLink(
    deepLink: deepLink,
    verificationKey: verificationKey,
  );

  await sendToBackend(token);
} on VerifySpeedException catch (error) {
  if (error.type != .cancelled) showError(error);
}
```

Also call `cancel(verificationKey: verificationKey)` when the user leaves your screen.

### Code

Before:

```dart
await VerifySpeedPlugin.instance.verifyPhoneNumberWithOtp(
  phoneNumber: phoneNumber,
  verificationKey: verificationKey,
);

await VerifySpeedPlugin.instance.validateOtp(
  otpCode: code,
  verificationKey: verificationKey,
  onSuccess: (token) => sendToBackend(token),
  onFailure: (error) => showError(error),
);
```

After. Your backend already sent the code:

```dart
try {
  final token = await VerifySpeedPlugin.instance.validateOtp(
    otpCode: code,
    verificationKey: verificationKey,
  );

  await sendToBackend(token);
} on VerifySpeedException catch (error) {
  showError(error);
}
```

### After a restart

Before:

```dart
await VerifySpeedPlugin.instance.checkInterruptedSession(
  onSuccess: (token) => sendToBackend(token),
);
```

After:

```dart
switch (await VerifySpeedPlugin.instance.checkInterruptedSession()) {
  case InterruptedSessionCompleted(:final token):
    await sendToBackend(token);
  case InterruptedSessionPending():
    // The message has not arrived yet. This call checks only once,
    // so call it again after a few seconds.
    showStatus('Not finished yet');
  case InterruptedSessionNotFound():
    break;
}
```

The [README](README.md#if-the-app-was-closed) has the complete version, which asks again until there is a result.
