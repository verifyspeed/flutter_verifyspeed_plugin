# Phone checklist

Run this with a release build of the example, on one Android phone and one iPhone, before each release. Steps with (billed) finish a real verification.

| Step | Expected |
|---|---|
| WhatsApp message: send it and come back (billed) | The phone number is shown |
| Telegram message: send it and come back (billed) | The phone number is shown |
| WhatsApp, Telegram or SMS code: enter it (billed) | The phone number is shown |
| Enter a wrong code | "This code is not correct", and the code can be entered again |
| Open the messenger and come back without sending | The app waits, and offers to open it again |
| Tap "open again" twice, quickly | The messenger opens once |
| Close the app while the messenger is open, and start it again | A card with the time left. "Open again" does not give more time |
| Wait until the time is over | "Expired" right after 0:00. After a restart, there is no card |
| Come back after more than 5 minutes | "Expired" |
| Cancel while waiting, and restart the app | There is no card |
| Choose a messenger that is not installed | Its store page opens, and the app says why |
| Turn on airplane mode while waiting, and turn it off again | An error, and "check again" continues |
| iPhone: do not allow opening the messenger | The app says so, and the button is offered again |
| Android: rotate the phone while waiting | The verification goes on |
