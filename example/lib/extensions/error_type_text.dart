import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';

extension ErrorTypeText on VerifySpeedErrorType {
  /// What a user should read. The message of the exception is only for logs.
  String get text => switch (this) {
    .network => 'There is no connection.',
    .rateLimited => 'Too many tries. Wait a moment.',
    .invalidOtp => 'This code is not correct.',
    .appNotInstalled => 'The app is not installed. Install it and start again.',
    .userCancelled => 'The messenger was not opened.',
    .verificationTimedOut => 'The verification has expired. Start again.',
    .verificationNotActive => 'This verification is over. Start again.',
    .clientKeyNotSet => 'The client key is not correct.',
    _ => 'Something went wrong. Start again.',
  };
}
