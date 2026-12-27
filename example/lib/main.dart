import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:flutter_verifyspeed_plugin_example/backend/backend.dart';
import 'package:flutter_verifyspeed_plugin_example/home/home_page.dart';
import 'package:flutter_verifyspeed_plugin_example/settings/keys.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatelessWidget {
  const ExampleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'VerifySpeed example',
    theme: ThemeData(colorSchemeSeed: Colors.green),
    home: HomePage(
      keys: Keys.fromEnvironment,
      plugin: VerifySpeedPlugin.instance,
      createBackend: (serverKey) => Backend(serverKey: serverKey),
    ),
  );
}
