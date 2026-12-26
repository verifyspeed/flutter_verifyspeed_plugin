class Keys {
  const Keys({required this.client, required this.server});

  /// Set by `--dart-define-from-file=keys.json`. Never put keys in the source.
  static const fromEnvironment = Keys(
    client: String.fromEnvironment('VERIFYSPEED_CLIENT_KEY'),
    server: String.fromEnvironment('VERIFYSPEED_SERVER_KEY'),
  );

  final String client;

  /// Only here because the example plays the part of your server too.
  final String server;

  bool get areMissing => client.isEmpty || server.isEmpty;
}
