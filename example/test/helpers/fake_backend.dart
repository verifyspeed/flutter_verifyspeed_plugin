import 'package:flutter_verifyspeed_plugin_example/backend/backend.dart';

class FakeBackend extends Backend {
  FakeBackend() : super(serverKey: '');

  final List<List<String?>> created = [];
  final List<String> tokens = [];

  Verification verification = const Verification(
    deepLink: 'whatsapp://send',
    verificationKey: 'key',
  );
  BackendException? error;

  @override
  Future<Verification> createVerification({
    required String methodName,
    String? phoneNumber,
    String language = 'en',
  }) async {
    final error = this.error;

    created.add([methodName, phoneNumber]);

    if (error != null) throw error;

    return verification;
  }

  @override
  Future<String> verifiedPhoneNumber(String token) async {
    final error = this.error;

    tokens.add(token);

    if (error != null) throw error;

    return '+9647700000000';
  }
}
