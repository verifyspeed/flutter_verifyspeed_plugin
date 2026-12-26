import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:flutter_verifyspeed_plugin_example/settings/keys.dart';

/// Returns the new [Keys]. They are kept in memory only.
class SettingsPage extends StatefulWidget {
  const SettingsPage({required this.keys, required this.plugin, super.key});

  final Keys keys;
  final VerifySpeedPlugin plugin;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final _client = TextEditingController(text: widget.keys.client);
  late final _server = TextEditingController(text: widget.keys.server);
  late final _version = widget.plugin.nativeSdkVersion();

  @override
  void dispose() {
    _client.dispose();
    _server.dispose();

    super.dispose();
  }

  void _save() => Navigator.pop(
    context,
    Keys(client: _client.text.trim(), server: _server.text.trim()),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Settings')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _KeyField(label: 'Client key', controller: _client),
        const SizedBox(height: 16),
        _KeyField(label: 'Server key', controller: _server),
        const SizedBox(height: 8),
        const Text(
          'A real app never has the server key. The example needs it, because '
          'it plays the part of your server too.',
        ),
        const SizedBox(height: 24),
        FilledButton(onPressed: _save, child: const Text('Save')),
        const SizedBox(height: 24),
        FutureBuilder(
          future: _version,
          builder: (context, snapshot) => Text(
            'Native SDK ${snapshot.data ?? ''}',
            textAlign: TextAlign.center,
          ),
        ),
      ],
    ),
  );
}

class _KeyField extends StatelessWidget {
  const _KeyField({required this.label, required this.controller});

  final String label;
  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => TextField(
    autocorrect: false,
    obscureText: true,
    controller: controller,
    enableSuggestions: false,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
  );
}
