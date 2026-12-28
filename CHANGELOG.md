## 2.0.0-rc.2

- Uses version 2.0.0-rc.4 of the VerifySpeed SDKs for Android and iOS, which work with the current error codes of the VerifySpeed service. Please update from 2.0.0-rc.1: with it, a message verification can end with `verificationFailed` when the user returns before the message has arrived.
- An expired code gives `verificationNotActive`, and a code that was already accepted gives its token.
- Too many wrong codes give `verificationFailed`. Create a new verification then.

## 2.0.0-rc.1

Built on the new VerifySpeed SDKs for Android and iOS. See the [migration guide](https://github.com/verifyspeed/flutter_verifyspeed_plugin/blob/main/MIGRATION.md) for what to change in your app.

- Calls return their result, and every failed call throws a `VerifySpeedException` with a `type` to decide by.
- `initialize` takes the client key and returns a list of `VerifySpeedMethod`.
- `verifyWithDeepLink` replaces `verifyPhoneNumberWithDeepLink`. It can open the messenger again for the same verification, and `onPending` tells that the message has not arrived yet.
- `verifyPhoneNumberWithOtp` is removed: your backend sends the phone number when it creates the verification.
- `checkInterruptedSession` tells whether a verification is completed, still pending or not found. A pending one has what you need for an "open again" button and a countdown.
- `notifyOnResumed` is removed: the plugin notices by itself that the user is back.
- New: `cancel`, `setCrashReporting` and `nativeSdkVersion`.
- A short network problem does not end a message verification.
- Android: the SDK comes from Maven Central, and JitPack is not needed anymore.
- iOS: Swift Package Manager is supported, and CocoaPods still works.
- Requires Flutter 3.44, and iOS 15 or later.

## 0.0.27

- Update Dependencies

## 0.0.26

- Update Dependencies

## 0.0.25

- Update README file

## 0.0.24

- BREAK CHANGES: Dyanmic OTP Removed
- Improvement and bug fixes

## 0.0.23

- Improvement and bug fixes

## 0.0.22

- Add Dynamic OTP
- Improvement and bug fixes

## 0.0.21

- Improvement and bug fixes
- Update dependencies
- Update compileSdkVersion to 35

## 0.0.20

- Improvement and bug fixes
- Update dependencies
- Change minSdk version to 24

## 0.0.19

- Improvement and bug fixes

## 0.0.18

- Improvement and bug fixes

## 0.0.17

- Update Dependencies

## 0.0.16

- Improvement and bug fixes

## 0.0.15

- Improvement and bug fixes

## 0.0.14

- Improvement and bug fixes

## 0.0.13

- Improvement and bug fixes

## 0.0.12

- Update Documentation
- Improvement and bug fixes

## 0.0.11

- Update Documentation

## 0.0.10

- Update Documentation
- Fix bug while validate otp in ios
- Improvement and bug fixes

## 0.0.9

- Breaking change: verify phone number process is changed
- Improvement and bug fixes

## 0.0.8

- Improvement and bug fixes

## 0.0.7

- Improvement and bug fixes

## 0.0.6

- Improvement and bug fixes

## 0.0.5

- Improvement and bug fixes

## 0.0.4

- Improvement and bug fixes

## 0.0.3

- Fix Bug while navigate to store

## 0.0.2

- Update flutter sdk version

## 0.0.1

- Initial release
