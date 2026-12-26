import 'dart:convert';
import 'dart:io';

/// Plays the part of YOUR server, so that the example works without one.
///
/// Do not copy this into an app. The server key must stay on your server, which
/// makes these two calls for the app.
class Backend {
  Backend({
    required this.serverKey,
    this.baseUrl = 'https://api.verifyspeed.com/v1/',
  });

  final String serverKey;
  final String baseUrl;

  /// Creates a real verification, which is billed if it succeeds.
  Future<Verification> createVerification({
    required String methodName,
    String? phoneNumber,
    String language = 'en',
  }) async {
    final answer = await _send(
      'POST',
      'verifications/create',
      body: {
        'methodName': methodName,
        'language': language,
        'phoneNumber': ?phoneNumber,
      },
    );
    final verificationKey = answer['verificationkey'];
    final deepLink = answer['deeplink'];

    if (verificationKey is! String) throw const BackendException.unexpected();

    return Verification(
      deepLink: deepLink is String && deepLink.isNotEmpty ? deepLink : null,
      verificationKey: verificationKey,
    );
  }

  /// Exchanges the token of the plugin for the verified phone number.
  Future<String> verifiedPhoneNumber(String token) async {
    final answer = await _send(
      'GET',
      'verifications/result',
      headers: {'token': token},
    );
    final phoneNumber = answer['phonenumber'];

    if (phoneNumber is! String) throw const BackendException.unexpected();

    return phoneNumber;
  }

  /// Returns the fields of the answer, with names in lower case.
  Future<Map<String, Object?>> _send(
    String method,
    String path, {
    Map<String, String> headers = const {},
    Map<String, String>? body,
  }) async {
    if (serverKey.isEmpty) {
      throw const BackendException('Add your server key in the settings');
    }

    final client = HttpClient()..connectionTimeout = _timeout;

    try {
      final request = await client.openUrl(method, Uri.parse('$baseUrl$path'));

      request
        ..followRedirects = false
        ..headers.set('server-key', serverKey);
      headers.forEach(request.headers.set);

      if (body != null) {
        request
          ..headers.contentType = ContentType.json
          ..write(jsonEncode(body));
      }

      final response = await request.close().timeout(_timeout);
      final text = await utf8.decodeStream(response).timeout(_timeout);

      return _fieldsOf(text, response.statusCode);
    } on FormatException {
      throw const BackendException.unexpected();
    } on Exception catch (error) {
      if (error is BackendException) rethrow;

      throw const BackendException('The backend can not be reached');
    } finally {
      client.close(force: true);
    }
  }

  Map<String, Object?> _fieldsOf(String text, int status) {
    final Object? json = jsonDecode(text);

    if (json is! Map<String, Object?>) {
      throw const BackendException.unexpected();
    }

    if (status < 200 || status > 299) {
      throw BackendException('${json['title'] ?? 'Refused'} (HTTP $status)');
    }

    return json.map((name, value) => MapEntry(name.toLowerCase(), value));
  }

  static const _timeout = Duration(seconds: 20);
}

class Verification {
  const Verification({
    required this.verificationKey,
    this.deepLink,
    this.expiresAt,
  });

  final String verificationKey;

  /// Only for the message methods.
  final String? deepLink;

  /// Only known for a verification from before a restart.
  final DateTime? expiresAt;
}

class BackendException implements Exception {
  const BackendException(this.message);

  const BackendException.unexpected() : this('Unexpected answer');

  final String message;

  @override
  String toString() => 'BackendException: $message';
}
