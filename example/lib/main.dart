import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';

void main() => runApp(const ExampleApp());

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key});

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  final Future<String> _version = VerifySpeedPlugin.instance.nativeSdkVersion();

  @override
  Widget build(BuildContext context) => MaterialApp(
        home: Scaffold(
          appBar: AppBar(title: const Text('VerifySpeed example')),
          body: Center(
            child: FutureBuilder(
              future: _version,
              builder: (context, snapshot) =>
                  Text('SDK ${snapshot.data ?? snapshot.error ?? '…'}'),
            ),
          ),
        ),
      );
}
