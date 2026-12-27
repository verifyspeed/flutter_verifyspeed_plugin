# VerifySpeed example

Shows a complete verification with `flutter_verifyspeed_plugin`: by message and by code, with waiting, cancelling, errors, and continuing after the app was closed.

## Run it

1. Create `example/keys.json` with your keys. Git ignores this file.

   ```json
   {
     "VERIFYSPEED_CLIENT_KEY": "...",
     "VERIFYSPEED_SERVER_KEY": "..."
   }
   ```

2. Start the app on a real phone that has WhatsApp or Telegram:

   ```sh
   cd example
   flutter run --dart-define-from-file=keys.json
   ```

You can also type the keys in the settings of the app. They are then forgotten when the app is closed.

The verifications are real, and a successful one is billed.

## Do not copy the server key into your app

This example has no server, so [`lib/backend/backend.dart`](lib/backend/backend.dart) plays that part and uses the server key. In your project, these two calls belong on your server. Do not publish or share a build of this example that contains your keys.

## Where to look

| File | Shows |
|---|---|
| [`lib/verification/verification_page.dart`](lib/verification/verification_page.dart) | One verification, from the first tap to the phone number |
| [`lib/extensions/continue_verification.dart`](lib/extensions/continue_verification.dart) | Asking again until an interrupted verification has a result |
| [`lib/home/last_verification_card.dart`](lib/home/last_verification_card.dart) | Continuing after a restart, with a button and a countdown |
| [`lib/backend/backend.dart`](lib/backend/backend.dart) | What your server does |
