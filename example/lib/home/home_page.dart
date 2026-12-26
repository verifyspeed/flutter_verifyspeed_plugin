import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:flutter_verifyspeed_plugin_example/backend/backend.dart';
import 'package:flutter_verifyspeed_plugin_example/extensions/extensions.dart';
import 'package:flutter_verifyspeed_plugin_example/home/last_verification_card.dart';
import 'package:flutter_verifyspeed_plugin_example/home/methods_view.dart';
import 'package:flutter_verifyspeed_plugin_example/settings/keys.dart';
import 'package:flutter_verifyspeed_plugin_example/settings/settings_page.dart';
import 'package:flutter_verifyspeed_plugin_example/verification/verification_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    required this.keys,
    required this.plugin,
    required this.createBackend,
    super.key,
  });

  final Keys keys;
  final VerifySpeedPlugin plugin;
  final Backend Function(String serverKey) createBackend;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Keys _keys = widget.keys;
  late Backend _backend = widget.createBackend(_keys.server);

  bool _continuesLastVerification = true;

  Future<void> _openSettings() async {
    final keys = await Navigator.push(
      context,
      MaterialPageRoute<Keys>(
        builder: (_) => SettingsPage(keys: _keys, plugin: widget.plugin),
      ),
    );

    if (keys == null || !mounted) return;

    setState(() {
      _keys = keys;
      _backend = widget.createBackend(keys.server);
    });
  }

  void _openAgain(InterruptedSessionPending session) {
    final method = session.method;

    if (method == null) return;

    _verify(
      method,
      interrupted: Verification(
        deepLink: session.deepLink,
        verificationKey: session.verificationKey,
        expiresAt: session.expiresAt,
      ),
    );
  }

  Future<void> _verify(
    VerifySpeedMethod method, {
    Verification? interrupted,
  }) async {
    setState(() => _continuesLastVerification = false);

    await Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) => VerificationPage(
          method: method,
          plugin: widget.plugin,
          backend: _backend,
          interrupted: interrupted,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('VerifySpeed example'),
      actions: [
        IconButton(
          tooltip: 'Settings',
          onPressed: _openSettings,
          icon: const Icon(Icons.settings),
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (_continuesLastVerification)
          LastVerificationCard(
            plugin: widget.plugin,
            backend: _backend,
            onOpenAgain: _openAgain,
          ),
        if (_keys.areMissing)
          FilledButton(
            onPressed: _openSettings,
            child: const Text('Add your keys'),
          )
        else
          MethodsView(
            key: ValueKey(_keys.client),
            plugin: widget.plugin,
            clientKey: _keys.client,
            onSelected: _verify,
          ),
      ],
    ),
  );
}
