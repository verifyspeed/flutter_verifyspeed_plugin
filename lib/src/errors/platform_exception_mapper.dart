import 'package:flutter/services.dart';
import 'package:flutter_verifyspeed_plugin/src/errors/verifyspeed_exception.dart';

/// Turns errors of the native side into [VerifySpeedException].
extension PlatformExceptionMapper on PlatformException {
  /// The same error for the app.
  VerifySpeedException toVerifySpeedException() {
    final Object? details = this.details;
    final values = details is Map ? details : const <Object?, Object?>{};
    final errorCode = values['code'];
    final httpStatus = values['httpStatus'];

    return VerifySpeedException(
      code: errorCode is String ? errorCode : null,
      type: VerifySpeedErrorType.values.firstWhere(
        (type) => type.name.toLowerCase() == code.toLowerCase(),
        orElse: () => VerifySpeedErrorType.unknown,
      ),
      message: message ?? 'No details',
      httpStatus: httpStatus is int ? httpStatus : null,
    );
  }
}
