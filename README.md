# VerifySpeed for Flutter

Phone number verification for Flutter apps with [VerifySpeed](https://verifyspeed.com). Your users verify their number by sending a WhatsApp or Telegram message, or with a code by WhatsApp, Telegram or SMS.

| | Requires |
|---|---|
| Flutter | 3.44 or later |
| Android | `minSdk` 24 or later |
| iOS | 15 or later |

Updating from 0.0.x? See the [migration guide](https://github.com/verifyspeed/flutter_verifyspeed_plugin/blob/main/MIGRATION.md).

## Install

```yaml
dependencies:
  flutter_verifyspeed_plugin: ^2.0.0-rc.1
```

**Android:** nothing else to do.

**iOS:** set the minimum version of your app to iOS 15. Then add the messengers to `ios/Runner/Info.plist`, so that the plugin can tell whether they are installed:

```xml
<key>LSApplicationQueriesSchemes</key>
<array>
    <string>whatsapp</string>
    <string>tg</string>
    <string>viber</string>
</array>
```

The plugin contains the VerifySpeed SDKs for Android and iOS. Do not add them to your app separately.

## How it works

1. The user picks a method. Your app sends its `methodName` to your backend, and for the code methods also the phone number.
2. Your backend creates the verification with your server key, and gives the app a `verificationKey`. For the message methods it also gives a `deepLink`. For the code methods, the code is sent to the user at this moment.
3. The app finishes the verification with this plugin and gets a token.
4. Your app sends the token to your backend, which exchanges it for the verified phone number. Do not trust a phone number that comes from the app.

Never put the server key in the app. The [example](https://github.com/verifyspeed/flutter_verifyspeed_plugin/tree/main/example) shows the two calls that your backend makes.

## Get the methods

```dart
final methods = await VerifySpeedPlugin.instance.initialize(
  clientKey: 'YOUR_CLIENT_KEY',
);

for (final method in methods) {
  print('${method.displayName}: ${method.methodName}');
}
```

Show the `displayName` to the user, and send the `methodName` to your backend. Names that end in `-message` are message methods, and names that end in `-otp` are code methods.

## Verify by message

```dart
Future<void> verifyByMessage(String deepLink, String verificationKey) async {
  try {
    final token = await VerifySpeedPlugin.instance.verifyWithDeepLink(
      deepLink: deepLink,
      verificationKey: verificationKey,
      onPending: () => showStatus('Your message has not arrived yet'),
    );

    await sendToBackend(token);
  } on VerifySpeedException catch (error) {
    // Your app cancelled it or started another one: nothing to show.
    if (error.type != .cancelled) showError(error);
  }
}
```

This opens the messenger with a prepared message. The user sends it and comes back to your app, and then you get the token. You get it only once, so keep it until your backend has accepted it, for example if the connection is lost.

- **The user has 5 minutes** to send the message and to come back to your app. After that there is no token, even if the message arrived.
- **`onPending`** is called when the user is back but the message has not arrived yet. A result still follows.
- **If the messenger is not installed**, its store page opens and you get the error `appNotInstalled`. Let the user start again after installing it. With `redirectToStore: false`, no store page opens.
- **To open the messenger again**, for example if the user closed it too early, make the same call with the same `deepLink` and `verificationKey`. The 5 minutes do not start again.
- **Only one message verification runs at a time.** A new one ends the one before with the error `cancelled`.

### If the user gives up

There is no result while the user stays in the messenger. So offer a way to cancel, and also cancel when the user leaves your screen:

```dart
await VerifySpeedPlugin.instance.cancel(verificationKey: verificationKey);
```

The running `verifyWithDeepLink` call then fails with `cancelled`.

### If the app was closed

The system can close your app while the user is in the messenger. So ask for the result when your app starts. This example belongs in a `State`:

```dart
Future<void> continueVerification() async {
  while (mounted) {
    try {
      switch (await VerifySpeedPlugin.instance.checkInterruptedSession()) {
        case InterruptedSessionCompleted(:final token):
          return await sendToBackend(token);
        case InterruptedSessionNotFound():
          return;
        case InterruptedSessionPending(:final expiresAt):
          showStatus('Waiting for your message until $expiresAt');
      }
    } on VerifySpeedException catch (error) {
      final canTryAgain = switch (error.type) {
        .network || .server || .rateLimited => true,
        _ => false,
      };

      if (!canTryAgain) return showError(error);
    }

    await Future<void>.delayed(const Duration(seconds: 3));
  }
}
```

Do the same after `verifyWithDeepLink` failed with `network`, `server`, `rateLimited` or `interrupted`. The verification is then not lost.

While it is pending, the user may have closed the messenger before sending the message. `InterruptedSessionPending` has what you need for a button that opens it again: pass its `deepLink` and `verificationKey` to `verifyWithDeepLink`, and stop calling `checkInterruptedSession`. Use `methodName` for the text of the button, and `expiresAt` for a countdown. If `deepLink` is null, let the user start a new verification.

### If your app has accounts

Save the `verificationKey` with the user who started the verification. Use the token of `InterruptedSessionCompleted` only if its `verificationKey` belongs to the user who is signed in now. When a user signs out, call `cancel()` without a key.

## Verify by code

The code was sent when your backend created the verification. Pass it as the user typed it:

```dart
Future<void> verifyByCode(String code, String verificationKey) async {
  try {
    final token = await VerifySpeedPlugin.instance.validateOtp(
      otpCode: code,
      verificationKey: verificationKey,
    );

    await sendToBackend(token);
  } on VerifySpeedException catch (error) {
    showError(error);
  }
}
```

## Errors

Every failed call throws a `VerifySpeedException`. Decide by its `type`:

| Type | What to do |
|---|---|
| `invalidOtp` | Let the user enter the code again |
| `network`, `server`, `rateLimited` | Message: call `checkInterruptedSession`. Code: let the user send the same code again after a short wait |
| `interrupted` | Android closed the screen: call `checkInterruptedSession` |
| `cancelled` | Your app cancelled it or started another one: nothing to show |
| `userCancelled` | The user did not allow iOS to open the messenger: offer the button again |
| `appNotInstalled` | Let the user install the messenger and start again, or offer another method |
| `verificationTimedOut`, `verificationFailed`, `verificationNotActive`, `invalidDeepLink` | Create a new verification |
| `clientKeyNotSet`, `client`, `insufficientBalance` | Check your keys, your request and your VerifySpeed balance |
| `activityNotSet` | Android: start the verification while your app is on the screen |
| `unknown` | Show a general error, and let the user start again |

New types can be added, so always handle the others like `unknown`.

`message` is for your logs, not for your users. If you ask VerifySpeed for help, send the `code`, the `httpStatus` and the result of `nativeSdkVersion()`.

## Crash reports

If a VerifySpeed SDK itself fails unexpectedly, it sends a short report to VerifySpeed. A report never contains phone numbers, codes, keys or tokens. On Android, consider this in the Data safety form of Google Play, as crash logs.

The reports are on by default. To turn them off, call this each time your app starts:

```dart
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await VerifySpeedPlugin.instance.setCrashReporting(false);

  runApp(const MyApp());
}
```

## Example

The [example app](https://github.com/verifyspeed/flutter_verifyspeed_plugin/tree/main/example) has the whole flow: all methods, waiting, cancelling, errors, and continuing after a restart.

## License

MIT
