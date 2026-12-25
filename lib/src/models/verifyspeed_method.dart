import 'package:flutter/foundation.dart';

/// A verification method that your users can choose.
@immutable
final class VerifySpeedMethod {
  /// Creates a method. Apps get methods from `VerifySpeedPlugin.initialize`.
  const VerifySpeedMethod({
    required this.methodName,
    required this.displayName,
  });

  /// The name that your backend needs to create a verification, for example
  /// `whatsapp-message`.
  final String methodName;

  /// The name to show to the user, for example `WhatsApp`.
  final String displayName;

  @override
  bool operator ==(Object other) =>
      other is VerifySpeedMethod &&
      other.methodName == methodName &&
      other.displayName == displayName;

  @override
  int get hashCode => Object.hash(methodName, displayName);

  @override
  String toString() => 'VerifySpeedMethod($methodName, $displayName)';
}
