import 'package:flutter/material.dart';
import 'package:flutter_verifyspeed_plugin/flutter_verifyspeed_plugin.dart';
import 'package:flutter_verifyspeed_plugin_example/extensions/extensions.dart';
import 'package:flutter_verifyspeed_plugin_example/widgets/widgets.dart';

class MethodsView extends StatefulWidget {
  const MethodsView({
    required this.plugin,
    required this.clientKey,
    required this.onSelected,
    super.key,
  });

  final VerifySpeedPlugin plugin;
  final String clientKey;
  final ValueChanged<VerifySpeedMethod> onSelected;

  @override
  State<MethodsView> createState() => _MethodsViewState();
}

class _MethodsViewState extends State<MethodsView> {
  List<VerifySpeedMethod>? _methods;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final methods = await widget.plugin.initialize(
        clientKey: widget.clientKey,
      );

      if (mounted) setState(() => _methods = methods);
    } on VerifySpeedException catch (error) {
      debugPrint('$error');

      if (mounted) setState(() => _error = error.type.text);
    }
  }

  void _retry() {
    setState(() => _error = null);
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final error = _error;
    final methods = _methods;

    if (error != null) return RetryView(error: error, onRetry: _retry);

    if (methods == null) return const LoadingView();

    return Column(
      children: methods
          .map(
            (method) => ListTile(
              title: Text(method.displayName),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => widget.onSelected(method),
            ),
          )
          .toList(),
    );
  }
}
