import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_verifyspeed_plugin_example/backend/backend.dart';

void main() {
  late HttpServer server;
  late Backend backend;
  late HttpRequest request;
  late String body;

  Future<void> serve(int status, String answer, {String? location}) async {
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    backend = Backend(
      serverKey: 'server key',
      baseUrl: 'http://127.0.0.1:${server.port}/',
    );
    server.listen((received) async {
      request = received;
      body = await utf8.decodeStream(received);

      if (location != null) {
        received.response.headers.set('location', location);
      }

      received.response
        ..statusCode = status
        ..write(answer);
      await received.response.close();
    });
  }

  test('creates a verification', () async {
    await serve(200, '{"verificationKey": "key", "DeepLink": "tg://resolve"}');

    final verification = await backend.createVerification(
      methodName: 'telegram-message',
    );

    expect(verification.verificationKey, 'key');
    expect(verification.deepLink, 'tg://resolve');
    expect(request.method, 'POST');
    expect(request.uri.path, '/verifications/create');
    expect(request.headers.value('server-key'), 'server key');
    expect(jsonDecode(body), {
      'methodName': 'telegram-message',
      'language': 'en',
    });
  });

  test('exchanges a token for the phone number', () async {
    await serve(200, '{"phoneNumber": "+9647700000000"}');

    expect(await backend.verifiedPhoneNumber('token'), '+9647700000000');
    expect(request.method, 'GET');
    expect(request.uri.path, '/verifications/result');
    expect(request.headers.value('token'), 'token');
  });

  test('explains a refusal', () async {
    await serve(400, '{"title": "Bad request"}');

    await expectLater(
      backend.verifiedPhoneNumber('token'),
      throwsA(
        isA<BackendException>().having(
          (error) => error.message,
          'message',
          'Bad request (HTTP 400)',
        ),
      ),
    );
  });

  test('does not send the server key to another address', () async {
    var requestCount = 0;
    final other = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => other.close(force: true));
    other.listen((received) async {
      requestCount++;
      received.response.write('{"phoneNumber": "+9647700000000"}');
      await received.response.close();
    });
    await serve(302, '{}', location: 'http://127.0.0.1:${other.port}/');

    await expectLater(
      backend.verifiedPhoneNumber('token'),
      throwsA(isA<BackendException>()),
    );
    expect(requestCount, 0);
  });

  test('survives answers that are not JSON', () async {
    for (final status in [200, 502]) {
      await serve(status, '<html>');

      await expectLater(
        backend.verifiedPhoneNumber('token'),
        throwsA(isA<BackendException>()),
      );
    }
  });

  test('reports a lost connection', () async {
    await serve(200, '{}');
    await server.close(force: true);

    await expectLater(
      backend.verifiedPhoneNumber('token'),
      throwsA(isA<BackendException>()),
    );
  });
}
